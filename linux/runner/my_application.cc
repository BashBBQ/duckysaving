#include "my_application.h"

#include <flutter_linux/flutter_linux.h>
#ifdef GDK_WINDOWING_WAYLAND
#include <gdk/gdkwayland.h>
#endif

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

// Posizione e grandezza della finestra, ricordate tra un avvio e l'altro in
// ~/.config/duckysaving/finestra.ini. Su Wayland la posizione la decide il
// compositor: si ricordano solo grandezza e finestra a tutto schermo.
typedef struct {
  gint x, y, larghezza, altezza;
  gboolean posizione_nota;
  gboolean massimizzata;
} PosizioneFinestra;

static PosizioneFinestra posizione = {0, 0, 1280, 720, FALSE, FALSE};

static gboolean su_wayland(GtkWidget* widget) {
#ifdef GDK_WINDOWING_WAYLAND
  return GDK_IS_WAYLAND_DISPLAY(gtk_widget_get_display(widget));
#else
  return FALSE;
#endif
}

static gchar* file_posizione() {
  return g_build_filename(g_get_user_config_dir(), "duckysaving",
                          "finestra.ini", nullptr);
}

static void leggi_posizione() {
  g_autofree gchar* percorso = file_posizione();
  g_autoptr(GKeyFile) file = g_key_file_new();
  if (!g_key_file_load_from_file(file, percorso, G_KEY_FILE_NONE, nullptr)) {
    return;
  }
  g_autoptr(GError) errore = nullptr;
  gint larghezza = g_key_file_get_integer(file, "finestra", "larghezza",
                                          &errore);
  gint altezza = g_key_file_get_integer(file, "finestra", "altezza", nullptr);
  if (errore != nullptr || larghezza < 400 || altezza < 300) return;
  posizione.larghezza = larghezza;
  posizione.altezza = altezza;
  posizione.massimizzata =
      g_key_file_get_boolean(file, "finestra", "massimizzata", nullptr);
  if (g_key_file_has_key(file, "finestra", "x", nullptr) &&
      g_key_file_has_key(file, "finestra", "y", nullptr)) {
    posizione.x = g_key_file_get_integer(file, "finestra", "x", nullptr);
    posizione.y = g_key_file_get_integer(file, "finestra", "y", nullptr);
    posizione.posizione_nota = TRUE;
  }
}

static void scrivi_posizione() {
  g_autofree gchar* percorso = file_posizione();
  g_autofree gchar* cartella = g_path_get_dirname(percorso);
  g_mkdir_with_parents(cartella, 0700);
  g_autoptr(GKeyFile) file = g_key_file_new();
  g_key_file_set_integer(file, "finestra", "larghezza", posizione.larghezza);
  g_key_file_set_integer(file, "finestra", "altezza", posizione.altezza);
  g_key_file_set_boolean(file, "finestra", "massimizzata",
                         posizione.massimizzata);
  if (posizione.posizione_nota) {
    g_key_file_set_integer(file, "finestra", "x", posizione.x);
    g_key_file_set_integer(file, "finestra", "y", posizione.y);
  }
  g_key_file_save_to_file(file, percorso, nullptr);
}

// Vero se il punto in alto a sinistra della finestra cade su uno schermo
// collegato: uno schermo staccato non deve lasciarla fuori vista.
static gboolean posizione_visibile(GtkWindow* window) {
  GdkDisplay* display = gtk_widget_get_display(GTK_WIDGET(window));
  for (int i = 0; i < gdk_display_get_n_monitors(display); i++) {
    GdkRectangle area;
    gdk_monitor_get_workarea(gdk_display_get_monitor(display, i), &area);
    if (posizione.x + 50 >= area.x && posizione.x < area.x + area.width &&
        posizione.y >= area.y && posizione.y < area.y + area.height) {
      return TRUE;
    }
  }
  return FALSE;
}

static gboolean finestra_cambiata(GtkWidget* widget, GdkEvent* event,
                                  gpointer data) {
  // Grandezza e posizione si tengono solo da finestra normale, così
  // togliendo il tutto schermo si torna alla grandezza di prima.
  if (!posizione.massimizzata) {
    GtkWindow* window = GTK_WINDOW(widget);
    gtk_window_get_size(window, &posizione.larghezza, &posizione.altezza);
    if (!su_wayland(widget)) {
      gtk_window_get_position(window, &posizione.x, &posizione.y);
      posizione.posizione_nota = TRUE;
    }
  }
  return FALSE;
}

static gboolean stato_cambiato(GtkWidget* widget, GdkEventWindowState* event,
                               gpointer data) {
  if (event->changed_mask & GDK_WINDOW_STATE_MAXIMIZED) {
    posizione.massimizzata =
        (event->new_window_state & GDK_WINDOW_STATE_MAXIMIZED) != 0;
  }
  return FALSE;
}

static gboolean finestra_chiusa(GtkWidget* widget, GdkEvent* event,
                                gpointer data) {
  scrivi_posizione();
  return FALSE;
}

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  leggi_posizione();
  gtk_window_set_default_size(window, posizione.larghezza, posizione.altezza);
  if (posizione.posizione_nota &&
      !su_wayland(GTK_WIDGET(window)) &&
      posizione_visibile(window)) {
    gtk_window_move(window, posizione.x, posizione.y);
  }
  if (posizione.massimizzata) gtk_window_maximize(window);
  g_signal_connect(window, "configure-event", G_CALLBACK(finestra_cambiata),
                   nullptr);
  g_signal_connect(window, "window-state-event", G_CALLBACK(stato_cambiato),
                   nullptr);
  g_signal_connect(window, "delete-event", G_CALLBACK(finestra_chiusa),
                   nullptr);

  // If you want to use a header bar, uncomment the following lines.
  // Header bars are commonly used in GNOME based desktop environments and
  // allow additional widgets to be added to the title bar.
  // See https://docs.gtk.org/gtk3/class.HeaderBar.html
  // GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
  // gtk_widget_show(GTK_WIDGET(header_bar));
  // gtk_header_bar_set_show_close_button(header_bar, TRUE);
  // gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));

  gtk_window_set_title(window, "DuckySaving");

  // Icona della finestra, presa dagli asset accanto all'eseguibile.
  g_autofree gchar* exe = g_file_read_link("/proc/self/exe", nullptr);
  if (exe != nullptr) {
    g_autofree gchar* dir = g_path_get_dirname(exe);
    g_autofree gchar* icona = g_build_filename(
        dir, "data", "flutter_assets", "assets", "icona", "icona.png", nullptr);
    gtk_window_set_icon_from_file(window, icona, nullptr);
  }

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
