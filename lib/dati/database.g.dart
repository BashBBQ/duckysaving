// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $ContiTable extends Conti with TableInfo<$ContiTable, Conto> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ContiTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nomeMeta = const VerificationMeta('nome');
  @override
  late final GeneratedColumn<String> nome = GeneratedColumn<String>(
    'nome',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(minTextLength: 1),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<TipoConto, String> tipo =
      GeneratedColumn<String>(
        'tipo',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<TipoConto>($ContiTable.$convertertipo);
  static const VerificationMeta _ordineMeta = const VerificationMeta('ordine');
  @override
  late final GeneratedColumn<int> ordine = GeneratedColumn<int>(
    'ordine',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _chiusoMeta = const VerificationMeta('chiuso');
  @override
  late final GeneratedColumn<bool> chiuso = GeneratedColumn<bool>(
    'chiuso',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("chiuso" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _chiusoIlMeta = const VerificationMeta(
    'chiusoIl',
  );
  @override
  late final GeneratedColumn<DateTime> chiusoIl = GeneratedColumn<DateTime>(
    'chiuso_il',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fuoriBudgetMeta = const VerificationMeta(
    'fuoriBudget',
  );
  @override
  late final GeneratedColumn<bool> fuoriBudget = GeneratedColumn<bool>(
    'fuori_budget',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("fuori_budget" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    nome,
    tipo,
    ordine,
    chiuso,
    chiusoIl,
    fuoriBudget,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'conti';
  @override
  VerificationContext validateIntegrity(
    Insertable<Conto> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('nome')) {
      context.handle(
        _nomeMeta,
        nome.isAcceptableOrUnknown(data['nome']!, _nomeMeta),
      );
    } else if (isInserting) {
      context.missing(_nomeMeta);
    }
    if (data.containsKey('ordine')) {
      context.handle(
        _ordineMeta,
        ordine.isAcceptableOrUnknown(data['ordine']!, _ordineMeta),
      );
    }
    if (data.containsKey('chiuso')) {
      context.handle(
        _chiusoMeta,
        chiuso.isAcceptableOrUnknown(data['chiuso']!, _chiusoMeta),
      );
    }
    if (data.containsKey('chiuso_il')) {
      context.handle(
        _chiusoIlMeta,
        chiusoIl.isAcceptableOrUnknown(data['chiuso_il']!, _chiusoIlMeta),
      );
    }
    if (data.containsKey('fuori_budget')) {
      context.handle(
        _fuoriBudgetMeta,
        fuoriBudget.isAcceptableOrUnknown(
          data['fuori_budget']!,
          _fuoriBudgetMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Conto map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Conto(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      nome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nome'],
      )!,
      tipo: $ContiTable.$convertertipo.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}tipo'],
        )!,
      ),
      ordine: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ordine'],
      )!,
      chiuso: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}chiuso'],
      )!,
      chiusoIl: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}chiuso_il'],
      ),
      fuoriBudget: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}fuori_budget'],
      )!,
    );
  }

  @override
  $ContiTable createAlias(String alias) {
    return $ContiTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<TipoConto, String, String> $convertertipo =
      const EnumNameConverter<TipoConto>(TipoConto.values);
}

class Conto extends DataClass implements Insertable<Conto> {
  final String id;
  final String nome;
  final TipoConto tipo;
  final int ordine;
  final bool chiuso;

  /// Quando il conto è stato chiuso; `null` per i conti chiusi prima che la
  /// data si salvasse (e per quelli importati già chiusi).
  final DateTime? chiusoIl;

  /// Conto fuori budget (investimenti, prestiti, crediti verso altri): il
  /// saldo si segue, ma i suoi movimenti non toccano categorie, "Da
  /// assegnare" e Report. Un trasferimento tra un conto nel budget e uno
  /// fuori conta, sul lato nel budget, come un'uscita o un'entrata.
  final bool fuoriBudget;
  const Conto({
    required this.id,
    required this.nome,
    required this.tipo,
    required this.ordine,
    required this.chiuso,
    this.chiusoIl,
    required this.fuoriBudget,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['nome'] = Variable<String>(nome);
    {
      map['tipo'] = Variable<String>($ContiTable.$convertertipo.toSql(tipo));
    }
    map['ordine'] = Variable<int>(ordine);
    map['chiuso'] = Variable<bool>(chiuso);
    if (!nullToAbsent || chiusoIl != null) {
      map['chiuso_il'] = Variable<DateTime>(chiusoIl);
    }
    map['fuori_budget'] = Variable<bool>(fuoriBudget);
    return map;
  }

  ContiCompanion toCompanion(bool nullToAbsent) {
    return ContiCompanion(
      id: Value(id),
      nome: Value(nome),
      tipo: Value(tipo),
      ordine: Value(ordine),
      chiuso: Value(chiuso),
      chiusoIl: chiusoIl == null && nullToAbsent
          ? const Value.absent()
          : Value(chiusoIl),
      fuoriBudget: Value(fuoriBudget),
    );
  }

  factory Conto.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Conto(
      id: serializer.fromJson<String>(json['id']),
      nome: serializer.fromJson<String>(json['nome']),
      tipo: $ContiTable.$convertertipo.fromJson(
        serializer.fromJson<String>(json['tipo']),
      ),
      ordine: serializer.fromJson<int>(json['ordine']),
      chiuso: serializer.fromJson<bool>(json['chiuso']),
      chiusoIl: serializer.fromJson<DateTime?>(json['chiusoIl']),
      fuoriBudget: serializer.fromJson<bool>(json['fuoriBudget']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'nome': serializer.toJson<String>(nome),
      'tipo': serializer.toJson<String>(
        $ContiTable.$convertertipo.toJson(tipo),
      ),
      'ordine': serializer.toJson<int>(ordine),
      'chiuso': serializer.toJson<bool>(chiuso),
      'chiusoIl': serializer.toJson<DateTime?>(chiusoIl),
      'fuoriBudget': serializer.toJson<bool>(fuoriBudget),
    };
  }

  Conto copyWith({
    String? id,
    String? nome,
    TipoConto? tipo,
    int? ordine,
    bool? chiuso,
    Value<DateTime?> chiusoIl = const Value.absent(),
    bool? fuoriBudget,
  }) => Conto(
    id: id ?? this.id,
    nome: nome ?? this.nome,
    tipo: tipo ?? this.tipo,
    ordine: ordine ?? this.ordine,
    chiuso: chiuso ?? this.chiuso,
    chiusoIl: chiusoIl.present ? chiusoIl.value : this.chiusoIl,
    fuoriBudget: fuoriBudget ?? this.fuoriBudget,
  );
  Conto copyWithCompanion(ContiCompanion data) {
    return Conto(
      id: data.id.present ? data.id.value : this.id,
      nome: data.nome.present ? data.nome.value : this.nome,
      tipo: data.tipo.present ? data.tipo.value : this.tipo,
      ordine: data.ordine.present ? data.ordine.value : this.ordine,
      chiuso: data.chiuso.present ? data.chiuso.value : this.chiuso,
      chiusoIl: data.chiusoIl.present ? data.chiusoIl.value : this.chiusoIl,
      fuoriBudget: data.fuoriBudget.present
          ? data.fuoriBudget.value
          : this.fuoriBudget,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Conto(')
          ..write('id: $id, ')
          ..write('nome: $nome, ')
          ..write('tipo: $tipo, ')
          ..write('ordine: $ordine, ')
          ..write('chiuso: $chiuso, ')
          ..write('chiusoIl: $chiusoIl, ')
          ..write('fuoriBudget: $fuoriBudget')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, nome, tipo, ordine, chiuso, chiusoIl, fuoriBudget);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Conto &&
          other.id == this.id &&
          other.nome == this.nome &&
          other.tipo == this.tipo &&
          other.ordine == this.ordine &&
          other.chiuso == this.chiuso &&
          other.chiusoIl == this.chiusoIl &&
          other.fuoriBudget == this.fuoriBudget);
}

class ContiCompanion extends UpdateCompanion<Conto> {
  final Value<String> id;
  final Value<String> nome;
  final Value<TipoConto> tipo;
  final Value<int> ordine;
  final Value<bool> chiuso;
  final Value<DateTime?> chiusoIl;
  final Value<bool> fuoriBudget;
  final Value<int> rowid;
  const ContiCompanion({
    this.id = const Value.absent(),
    this.nome = const Value.absent(),
    this.tipo = const Value.absent(),
    this.ordine = const Value.absent(),
    this.chiuso = const Value.absent(),
    this.chiusoIl = const Value.absent(),
    this.fuoriBudget = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ContiCompanion.insert({
    required String id,
    required String nome,
    required TipoConto tipo,
    this.ordine = const Value.absent(),
    this.chiuso = const Value.absent(),
    this.chiusoIl = const Value.absent(),
    this.fuoriBudget = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       nome = Value(nome),
       tipo = Value(tipo);
  static Insertable<Conto> custom({
    Expression<String>? id,
    Expression<String>? nome,
    Expression<String>? tipo,
    Expression<int>? ordine,
    Expression<bool>? chiuso,
    Expression<DateTime>? chiusoIl,
    Expression<bool>? fuoriBudget,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nome != null) 'nome': nome,
      if (tipo != null) 'tipo': tipo,
      if (ordine != null) 'ordine': ordine,
      if (chiuso != null) 'chiuso': chiuso,
      if (chiusoIl != null) 'chiuso_il': chiusoIl,
      if (fuoriBudget != null) 'fuori_budget': fuoriBudget,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ContiCompanion copyWith({
    Value<String>? id,
    Value<String>? nome,
    Value<TipoConto>? tipo,
    Value<int>? ordine,
    Value<bool>? chiuso,
    Value<DateTime?>? chiusoIl,
    Value<bool>? fuoriBudget,
    Value<int>? rowid,
  }) {
    return ContiCompanion(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      tipo: tipo ?? this.tipo,
      ordine: ordine ?? this.ordine,
      chiuso: chiuso ?? this.chiuso,
      chiusoIl: chiusoIl ?? this.chiusoIl,
      fuoriBudget: fuoriBudget ?? this.fuoriBudget,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (nome.present) {
      map['nome'] = Variable<String>(nome.value);
    }
    if (tipo.present) {
      map['tipo'] = Variable<String>(
        $ContiTable.$convertertipo.toSql(tipo.value),
      );
    }
    if (ordine.present) {
      map['ordine'] = Variable<int>(ordine.value);
    }
    if (chiuso.present) {
      map['chiuso'] = Variable<bool>(chiuso.value);
    }
    if (chiusoIl.present) {
      map['chiuso_il'] = Variable<DateTime>(chiusoIl.value);
    }
    if (fuoriBudget.present) {
      map['fuori_budget'] = Variable<bool>(fuoriBudget.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ContiCompanion(')
          ..write('id: $id, ')
          ..write('nome: $nome, ')
          ..write('tipo: $tipo, ')
          ..write('ordine: $ordine, ')
          ..write('chiuso: $chiuso, ')
          ..write('chiusoIl: $chiusoIl, ')
          ..write('fuoriBudget: $fuoriBudget, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GruppiCategorieTable extends GruppiCategorie
    with TableInfo<$GruppiCategorieTable, GruppoCategorie> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GruppiCategorieTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nomeMeta = const VerificationMeta('nome');
  @override
  late final GeneratedColumn<String> nome = GeneratedColumn<String>(
    'nome',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(minTextLength: 1),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ordineMeta = const VerificationMeta('ordine');
  @override
  late final GeneratedColumn<int> ordine = GeneratedColumn<int>(
    'ordine',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [id, nome, ordine];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'gruppi_categorie';
  @override
  VerificationContext validateIntegrity(
    Insertable<GruppoCategorie> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('nome')) {
      context.handle(
        _nomeMeta,
        nome.isAcceptableOrUnknown(data['nome']!, _nomeMeta),
      );
    } else if (isInserting) {
      context.missing(_nomeMeta);
    }
    if (data.containsKey('ordine')) {
      context.handle(
        _ordineMeta,
        ordine.isAcceptableOrUnknown(data['ordine']!, _ordineMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GruppoCategorie map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GruppoCategorie(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      nome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nome'],
      )!,
      ordine: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ordine'],
      )!,
    );
  }

  @override
  $GruppiCategorieTable createAlias(String alias) {
    return $GruppiCategorieTable(attachedDatabase, alias);
  }
}

class GruppoCategorie extends DataClass implements Insertable<GruppoCategorie> {
  final String id;
  final String nome;
  final int ordine;
  const GruppoCategorie({
    required this.id,
    required this.nome,
    required this.ordine,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['nome'] = Variable<String>(nome);
    map['ordine'] = Variable<int>(ordine);
    return map;
  }

  GruppiCategorieCompanion toCompanion(bool nullToAbsent) {
    return GruppiCategorieCompanion(
      id: Value(id),
      nome: Value(nome),
      ordine: Value(ordine),
    );
  }

  factory GruppoCategorie.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GruppoCategorie(
      id: serializer.fromJson<String>(json['id']),
      nome: serializer.fromJson<String>(json['nome']),
      ordine: serializer.fromJson<int>(json['ordine']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'nome': serializer.toJson<String>(nome),
      'ordine': serializer.toJson<int>(ordine),
    };
  }

  GruppoCategorie copyWith({String? id, String? nome, int? ordine}) =>
      GruppoCategorie(
        id: id ?? this.id,
        nome: nome ?? this.nome,
        ordine: ordine ?? this.ordine,
      );
  GruppoCategorie copyWithCompanion(GruppiCategorieCompanion data) {
    return GruppoCategorie(
      id: data.id.present ? data.id.value : this.id,
      nome: data.nome.present ? data.nome.value : this.nome,
      ordine: data.ordine.present ? data.ordine.value : this.ordine,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GruppoCategorie(')
          ..write('id: $id, ')
          ..write('nome: $nome, ')
          ..write('ordine: $ordine')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, nome, ordine);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GruppoCategorie &&
          other.id == this.id &&
          other.nome == this.nome &&
          other.ordine == this.ordine);
}

class GruppiCategorieCompanion extends UpdateCompanion<GruppoCategorie> {
  final Value<String> id;
  final Value<String> nome;
  final Value<int> ordine;
  final Value<int> rowid;
  const GruppiCategorieCompanion({
    this.id = const Value.absent(),
    this.nome = const Value.absent(),
    this.ordine = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GruppiCategorieCompanion.insert({
    required String id,
    required String nome,
    this.ordine = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       nome = Value(nome);
  static Insertable<GruppoCategorie> custom({
    Expression<String>? id,
    Expression<String>? nome,
    Expression<int>? ordine,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (nome != null) 'nome': nome,
      if (ordine != null) 'ordine': ordine,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GruppiCategorieCompanion copyWith({
    Value<String>? id,
    Value<String>? nome,
    Value<int>? ordine,
    Value<int>? rowid,
  }) {
    return GruppiCategorieCompanion(
      id: id ?? this.id,
      nome: nome ?? this.nome,
      ordine: ordine ?? this.ordine,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (nome.present) {
      map['nome'] = Variable<String>(nome.value);
    }
    if (ordine.present) {
      map['ordine'] = Variable<int>(ordine.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GruppiCategorieCompanion(')
          ..write('id: $id, ')
          ..write('nome: $nome, ')
          ..write('ordine: $ordine, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CategorieTable extends Categorie
    with TableInfo<$CategorieTable, Categoria> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CategorieTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _gruppoIdMeta = const VerificationMeta(
    'gruppoId',
  );
  @override
  late final GeneratedColumn<String> gruppoId = GeneratedColumn<String>(
    'gruppo_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES gruppi_categorie (id)',
    ),
  );
  static const VerificationMeta _nomeMeta = const VerificationMeta('nome');
  @override
  late final GeneratedColumn<String> nome = GeneratedColumn<String>(
    'nome',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(minTextLength: 1),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ordineMeta = const VerificationMeta('ordine');
  @override
  late final GeneratedColumn<int> ordine = GeneratedColumn<int>(
    'ordine',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nascostaMeta = const VerificationMeta(
    'nascosta',
  );
  @override
  late final GeneratedColumn<bool> nascosta = GeneratedColumn<bool>(
    'nascosta',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("nascosta" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _obiettivoImportoMeta = const VerificationMeta(
    'obiettivoImporto',
  );
  @override
  late final GeneratedColumn<int> obiettivoImporto = GeneratedColumn<int>(
    'obiettivo_importo',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _obiettivoScadenzaMeta = const VerificationMeta(
    'obiettivoScadenza',
  );
  @override
  late final GeneratedColumn<int> obiettivoScadenza = GeneratedColumn<int>(
    'obiettivo_scadenza',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<GestioneSforamento, String>
  sforamento = GeneratedColumn<String>(
    'sforamento',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: Constant(GestioneSforamento.daAssegnare.name),
  ).withConverter<GestioneSforamento>($CategorieTable.$convertersforamento);
  static const VerificationMeta _spesaFissaMeta = const VerificationMeta(
    'spesaFissa',
  );
  @override
  late final GeneratedColumn<bool> spesaFissa = GeneratedColumn<bool>(
    'spesa_fissa',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("spesa_fissa" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    gruppoId,
    nome,
    ordine,
    nascosta,
    obiettivoImporto,
    obiettivoScadenza,
    sforamento,
    spesaFissa,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'categorie';
  @override
  VerificationContext validateIntegrity(
    Insertable<Categoria> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('gruppo_id')) {
      context.handle(
        _gruppoIdMeta,
        gruppoId.isAcceptableOrUnknown(data['gruppo_id']!, _gruppoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_gruppoIdMeta);
    }
    if (data.containsKey('nome')) {
      context.handle(
        _nomeMeta,
        nome.isAcceptableOrUnknown(data['nome']!, _nomeMeta),
      );
    } else if (isInserting) {
      context.missing(_nomeMeta);
    }
    if (data.containsKey('ordine')) {
      context.handle(
        _ordineMeta,
        ordine.isAcceptableOrUnknown(data['ordine']!, _ordineMeta),
      );
    }
    if (data.containsKey('nascosta')) {
      context.handle(
        _nascostaMeta,
        nascosta.isAcceptableOrUnknown(data['nascosta']!, _nascostaMeta),
      );
    }
    if (data.containsKey('obiettivo_importo')) {
      context.handle(
        _obiettivoImportoMeta,
        obiettivoImporto.isAcceptableOrUnknown(
          data['obiettivo_importo']!,
          _obiettivoImportoMeta,
        ),
      );
    }
    if (data.containsKey('obiettivo_scadenza')) {
      context.handle(
        _obiettivoScadenzaMeta,
        obiettivoScadenza.isAcceptableOrUnknown(
          data['obiettivo_scadenza']!,
          _obiettivoScadenzaMeta,
        ),
      );
    }
    if (data.containsKey('spesa_fissa')) {
      context.handle(
        _spesaFissaMeta,
        spesaFissa.isAcceptableOrUnknown(data['spesa_fissa']!, _spesaFissaMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Categoria map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Categoria(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      gruppoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}gruppo_id'],
      )!,
      nome: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nome'],
      )!,
      ordine: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ordine'],
      )!,
      nascosta: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}nascosta'],
      )!,
      obiettivoImporto: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}obiettivo_importo'],
      ),
      obiettivoScadenza: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}obiettivo_scadenza'],
      ),
      sforamento: $CategorieTable.$convertersforamento.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}sforamento'],
        )!,
      ),
      spesaFissa: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}spesa_fissa'],
      )!,
    );
  }

  @override
  $CategorieTable createAlias(String alias) {
    return $CategorieTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<GestioneSforamento, String, String>
  $convertersforamento = const EnumNameConverter<GestioneSforamento>(
    GestioneSforamento.values,
  );
}

class Categoria extends DataClass implements Insertable<Categoria> {
  final String id;
  final String gruppoId;
  final String nome;
  final int ordine;
  final bool nascosta;

  /// Importo dell'obiettivo in centesimi, se la categoria ne ha uno.
  final int? obiettivoImporto;

  /// Scadenza dell'obiettivo come chiave `aaaamm` (vedi [Mese.chiave]).
  final int? obiettivoScadenza;

  /// Dove finisce lo sforamento a fine mese.
  final GestioneSforamento sforamento;

  /// Spesa fissa (affitto, rate, bollette): resta fuori dai colori del
  /// calendario dei giorni nel Report.
  final bool spesaFissa;
  const Categoria({
    required this.id,
    required this.gruppoId,
    required this.nome,
    required this.ordine,
    required this.nascosta,
    this.obiettivoImporto,
    this.obiettivoScadenza,
    required this.sforamento,
    required this.spesaFissa,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['gruppo_id'] = Variable<String>(gruppoId);
    map['nome'] = Variable<String>(nome);
    map['ordine'] = Variable<int>(ordine);
    map['nascosta'] = Variable<bool>(nascosta);
    if (!nullToAbsent || obiettivoImporto != null) {
      map['obiettivo_importo'] = Variable<int>(obiettivoImporto);
    }
    if (!nullToAbsent || obiettivoScadenza != null) {
      map['obiettivo_scadenza'] = Variable<int>(obiettivoScadenza);
    }
    {
      map['sforamento'] = Variable<String>(
        $CategorieTable.$convertersforamento.toSql(sforamento),
      );
    }
    map['spesa_fissa'] = Variable<bool>(spesaFissa);
    return map;
  }

  CategorieCompanion toCompanion(bool nullToAbsent) {
    return CategorieCompanion(
      id: Value(id),
      gruppoId: Value(gruppoId),
      nome: Value(nome),
      ordine: Value(ordine),
      nascosta: Value(nascosta),
      obiettivoImporto: obiettivoImporto == null && nullToAbsent
          ? const Value.absent()
          : Value(obiettivoImporto),
      obiettivoScadenza: obiettivoScadenza == null && nullToAbsent
          ? const Value.absent()
          : Value(obiettivoScadenza),
      sforamento: Value(sforamento),
      spesaFissa: Value(spesaFissa),
    );
  }

  factory Categoria.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Categoria(
      id: serializer.fromJson<String>(json['id']),
      gruppoId: serializer.fromJson<String>(json['gruppoId']),
      nome: serializer.fromJson<String>(json['nome']),
      ordine: serializer.fromJson<int>(json['ordine']),
      nascosta: serializer.fromJson<bool>(json['nascosta']),
      obiettivoImporto: serializer.fromJson<int?>(json['obiettivoImporto']),
      obiettivoScadenza: serializer.fromJson<int?>(json['obiettivoScadenza']),
      sforamento: $CategorieTable.$convertersforamento.fromJson(
        serializer.fromJson<String>(json['sforamento']),
      ),
      spesaFissa: serializer.fromJson<bool>(json['spesaFissa']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'gruppoId': serializer.toJson<String>(gruppoId),
      'nome': serializer.toJson<String>(nome),
      'ordine': serializer.toJson<int>(ordine),
      'nascosta': serializer.toJson<bool>(nascosta),
      'obiettivoImporto': serializer.toJson<int?>(obiettivoImporto),
      'obiettivoScadenza': serializer.toJson<int?>(obiettivoScadenza),
      'sforamento': serializer.toJson<String>(
        $CategorieTable.$convertersforamento.toJson(sforamento),
      ),
      'spesaFissa': serializer.toJson<bool>(spesaFissa),
    };
  }

  Categoria copyWith({
    String? id,
    String? gruppoId,
    String? nome,
    int? ordine,
    bool? nascosta,
    Value<int?> obiettivoImporto = const Value.absent(),
    Value<int?> obiettivoScadenza = const Value.absent(),
    GestioneSforamento? sforamento,
    bool? spesaFissa,
  }) => Categoria(
    id: id ?? this.id,
    gruppoId: gruppoId ?? this.gruppoId,
    nome: nome ?? this.nome,
    ordine: ordine ?? this.ordine,
    nascosta: nascosta ?? this.nascosta,
    obiettivoImporto: obiettivoImporto.present
        ? obiettivoImporto.value
        : this.obiettivoImporto,
    obiettivoScadenza: obiettivoScadenza.present
        ? obiettivoScadenza.value
        : this.obiettivoScadenza,
    sforamento: sforamento ?? this.sforamento,
    spesaFissa: spesaFissa ?? this.spesaFissa,
  );
  Categoria copyWithCompanion(CategorieCompanion data) {
    return Categoria(
      id: data.id.present ? data.id.value : this.id,
      gruppoId: data.gruppoId.present ? data.gruppoId.value : this.gruppoId,
      nome: data.nome.present ? data.nome.value : this.nome,
      ordine: data.ordine.present ? data.ordine.value : this.ordine,
      nascosta: data.nascosta.present ? data.nascosta.value : this.nascosta,
      obiettivoImporto: data.obiettivoImporto.present
          ? data.obiettivoImporto.value
          : this.obiettivoImporto,
      obiettivoScadenza: data.obiettivoScadenza.present
          ? data.obiettivoScadenza.value
          : this.obiettivoScadenza,
      sforamento: data.sforamento.present
          ? data.sforamento.value
          : this.sforamento,
      spesaFissa: data.spesaFissa.present
          ? data.spesaFissa.value
          : this.spesaFissa,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Categoria(')
          ..write('id: $id, ')
          ..write('gruppoId: $gruppoId, ')
          ..write('nome: $nome, ')
          ..write('ordine: $ordine, ')
          ..write('nascosta: $nascosta, ')
          ..write('obiettivoImporto: $obiettivoImporto, ')
          ..write('obiettivoScadenza: $obiettivoScadenza, ')
          ..write('sforamento: $sforamento, ')
          ..write('spesaFissa: $spesaFissa')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    gruppoId,
    nome,
    ordine,
    nascosta,
    obiettivoImporto,
    obiettivoScadenza,
    sforamento,
    spesaFissa,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Categoria &&
          other.id == this.id &&
          other.gruppoId == this.gruppoId &&
          other.nome == this.nome &&
          other.ordine == this.ordine &&
          other.nascosta == this.nascosta &&
          other.obiettivoImporto == this.obiettivoImporto &&
          other.obiettivoScadenza == this.obiettivoScadenza &&
          other.sforamento == this.sforamento &&
          other.spesaFissa == this.spesaFissa);
}

class CategorieCompanion extends UpdateCompanion<Categoria> {
  final Value<String> id;
  final Value<String> gruppoId;
  final Value<String> nome;
  final Value<int> ordine;
  final Value<bool> nascosta;
  final Value<int?> obiettivoImporto;
  final Value<int?> obiettivoScadenza;
  final Value<GestioneSforamento> sforamento;
  final Value<bool> spesaFissa;
  final Value<int> rowid;
  const CategorieCompanion({
    this.id = const Value.absent(),
    this.gruppoId = const Value.absent(),
    this.nome = const Value.absent(),
    this.ordine = const Value.absent(),
    this.nascosta = const Value.absent(),
    this.obiettivoImporto = const Value.absent(),
    this.obiettivoScadenza = const Value.absent(),
    this.sforamento = const Value.absent(),
    this.spesaFissa = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CategorieCompanion.insert({
    required String id,
    required String gruppoId,
    required String nome,
    this.ordine = const Value.absent(),
    this.nascosta = const Value.absent(),
    this.obiettivoImporto = const Value.absent(),
    this.obiettivoScadenza = const Value.absent(),
    this.sforamento = const Value.absent(),
    this.spesaFissa = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       gruppoId = Value(gruppoId),
       nome = Value(nome);
  static Insertable<Categoria> custom({
    Expression<String>? id,
    Expression<String>? gruppoId,
    Expression<String>? nome,
    Expression<int>? ordine,
    Expression<bool>? nascosta,
    Expression<int>? obiettivoImporto,
    Expression<int>? obiettivoScadenza,
    Expression<String>? sforamento,
    Expression<bool>? spesaFissa,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (gruppoId != null) 'gruppo_id': gruppoId,
      if (nome != null) 'nome': nome,
      if (ordine != null) 'ordine': ordine,
      if (nascosta != null) 'nascosta': nascosta,
      if (obiettivoImporto != null) 'obiettivo_importo': obiettivoImporto,
      if (obiettivoScadenza != null) 'obiettivo_scadenza': obiettivoScadenza,
      if (sforamento != null) 'sforamento': sforamento,
      if (spesaFissa != null) 'spesa_fissa': spesaFissa,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CategorieCompanion copyWith({
    Value<String>? id,
    Value<String>? gruppoId,
    Value<String>? nome,
    Value<int>? ordine,
    Value<bool>? nascosta,
    Value<int?>? obiettivoImporto,
    Value<int?>? obiettivoScadenza,
    Value<GestioneSforamento>? sforamento,
    Value<bool>? spesaFissa,
    Value<int>? rowid,
  }) {
    return CategorieCompanion(
      id: id ?? this.id,
      gruppoId: gruppoId ?? this.gruppoId,
      nome: nome ?? this.nome,
      ordine: ordine ?? this.ordine,
      nascosta: nascosta ?? this.nascosta,
      obiettivoImporto: obiettivoImporto ?? this.obiettivoImporto,
      obiettivoScadenza: obiettivoScadenza ?? this.obiettivoScadenza,
      sforamento: sforamento ?? this.sforamento,
      spesaFissa: spesaFissa ?? this.spesaFissa,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (gruppoId.present) {
      map['gruppo_id'] = Variable<String>(gruppoId.value);
    }
    if (nome.present) {
      map['nome'] = Variable<String>(nome.value);
    }
    if (ordine.present) {
      map['ordine'] = Variable<int>(ordine.value);
    }
    if (nascosta.present) {
      map['nascosta'] = Variable<bool>(nascosta.value);
    }
    if (obiettivoImporto.present) {
      map['obiettivo_importo'] = Variable<int>(obiettivoImporto.value);
    }
    if (obiettivoScadenza.present) {
      map['obiettivo_scadenza'] = Variable<int>(obiettivoScadenza.value);
    }
    if (sforamento.present) {
      map['sforamento'] = Variable<String>(
        $CategorieTable.$convertersforamento.toSql(sforamento.value),
      );
    }
    if (spesaFissa.present) {
      map['spesa_fissa'] = Variable<bool>(spesaFissa.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CategorieCompanion(')
          ..write('id: $id, ')
          ..write('gruppoId: $gruppoId, ')
          ..write('nome: $nome, ')
          ..write('ordine: $ordine, ')
          ..write('nascosta: $nascosta, ')
          ..write('obiettivoImporto: $obiettivoImporto, ')
          ..write('obiettivoScadenza: $obiettivoScadenza, ')
          ..write('sforamento: $sforamento, ')
          ..write('spesaFissa: $spesaFissa, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AssegnazioniTable extends Assegnazioni
    with TableInfo<$AssegnazioniTable, AssegnazioneMese> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AssegnazioniTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _categoriaIdMeta = const VerificationMeta(
    'categoriaId',
  );
  @override
  late final GeneratedColumn<String> categoriaId = GeneratedColumn<String>(
    'categoria_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categorie (id)',
    ),
  );
  static const VerificationMeta _meseMeta = const VerificationMeta('mese');
  @override
  late final GeneratedColumn<int> mese = GeneratedColumn<int>(
    'mese',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _importoMeta = const VerificationMeta(
    'importo',
  );
  @override
  late final GeneratedColumn<int> importo = GeneratedColumn<int>(
    'importo',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [categoriaId, mese, importo];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'assegnazioni';
  @override
  VerificationContext validateIntegrity(
    Insertable<AssegnazioneMese> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('categoria_id')) {
      context.handle(
        _categoriaIdMeta,
        categoriaId.isAcceptableOrUnknown(
          data['categoria_id']!,
          _categoriaIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_categoriaIdMeta);
    }
    if (data.containsKey('mese')) {
      context.handle(
        _meseMeta,
        mese.isAcceptableOrUnknown(data['mese']!, _meseMeta),
      );
    } else if (isInserting) {
      context.missing(_meseMeta);
    }
    if (data.containsKey('importo')) {
      context.handle(
        _importoMeta,
        importo.isAcceptableOrUnknown(data['importo']!, _importoMeta),
      );
    } else if (isInserting) {
      context.missing(_importoMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {categoriaId, mese};
  @override
  AssegnazioneMese map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AssegnazioneMese(
      categoriaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}categoria_id'],
      )!,
      mese: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mese'],
      )!,
      importo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}importo'],
      )!,
    );
  }

  @override
  $AssegnazioniTable createAlias(String alias) {
    return $AssegnazioniTable(attachedDatabase, alias);
  }
}

class AssegnazioneMese extends DataClass
    implements Insertable<AssegnazioneMese> {
  final String categoriaId;

  /// Chiave `aaaamm` del mese.
  final int mese;
  final int importo;
  const AssegnazioneMese({
    required this.categoriaId,
    required this.mese,
    required this.importo,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['categoria_id'] = Variable<String>(categoriaId);
    map['mese'] = Variable<int>(mese);
    map['importo'] = Variable<int>(importo);
    return map;
  }

  AssegnazioniCompanion toCompanion(bool nullToAbsent) {
    return AssegnazioniCompanion(
      categoriaId: Value(categoriaId),
      mese: Value(mese),
      importo: Value(importo),
    );
  }

  factory AssegnazioneMese.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AssegnazioneMese(
      categoriaId: serializer.fromJson<String>(json['categoriaId']),
      mese: serializer.fromJson<int>(json['mese']),
      importo: serializer.fromJson<int>(json['importo']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'categoriaId': serializer.toJson<String>(categoriaId),
      'mese': serializer.toJson<int>(mese),
      'importo': serializer.toJson<int>(importo),
    };
  }

  AssegnazioneMese copyWith({String? categoriaId, int? mese, int? importo}) =>
      AssegnazioneMese(
        categoriaId: categoriaId ?? this.categoriaId,
        mese: mese ?? this.mese,
        importo: importo ?? this.importo,
      );
  AssegnazioneMese copyWithCompanion(AssegnazioniCompanion data) {
    return AssegnazioneMese(
      categoriaId: data.categoriaId.present
          ? data.categoriaId.value
          : this.categoriaId,
      mese: data.mese.present ? data.mese.value : this.mese,
      importo: data.importo.present ? data.importo.value : this.importo,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AssegnazioneMese(')
          ..write('categoriaId: $categoriaId, ')
          ..write('mese: $mese, ')
          ..write('importo: $importo')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(categoriaId, mese, importo);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AssegnazioneMese &&
          other.categoriaId == this.categoriaId &&
          other.mese == this.mese &&
          other.importo == this.importo);
}

class AssegnazioniCompanion extends UpdateCompanion<AssegnazioneMese> {
  final Value<String> categoriaId;
  final Value<int> mese;
  final Value<int> importo;
  final Value<int> rowid;
  const AssegnazioniCompanion({
    this.categoriaId = const Value.absent(),
    this.mese = const Value.absent(),
    this.importo = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AssegnazioniCompanion.insert({
    required String categoriaId,
    required int mese,
    required int importo,
    this.rowid = const Value.absent(),
  }) : categoriaId = Value(categoriaId),
       mese = Value(mese),
       importo = Value(importo);
  static Insertable<AssegnazioneMese> custom({
    Expression<String>? categoriaId,
    Expression<int>? mese,
    Expression<int>? importo,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (categoriaId != null) 'categoria_id': categoriaId,
      if (mese != null) 'mese': mese,
      if (importo != null) 'importo': importo,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AssegnazioniCompanion copyWith({
    Value<String>? categoriaId,
    Value<int>? mese,
    Value<int>? importo,
    Value<int>? rowid,
  }) {
    return AssegnazioniCompanion(
      categoriaId: categoriaId ?? this.categoriaId,
      mese: mese ?? this.mese,
      importo: importo ?? this.importo,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (categoriaId.present) {
      map['categoria_id'] = Variable<String>(categoriaId.value);
    }
    if (mese.present) {
      map['mese'] = Variable<int>(mese.value);
    }
    if (importo.present) {
      map['importo'] = Variable<int>(importo.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AssegnazioniCompanion(')
          ..write('categoriaId: $categoriaId, ')
          ..write('mese: $mese, ')
          ..write('importo: $importo, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TransazioniTable extends Transazioni
    with TableInfo<$TransazioniTable, Transazione> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TransazioniTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contoIdMeta = const VerificationMeta(
    'contoId',
  );
  @override
  late final GeneratedColumn<String> contoId = GeneratedColumn<String>(
    'conto_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES conti (id)',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, String> data =
      GeneratedColumn<String>(
        'data',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($TransazioniTable.$converterdata);
  static const VerificationMeta _importoMeta = const VerificationMeta(
    'importo',
  );
  @override
  late final GeneratedColumn<int> importo = GeneratedColumn<int>(
    'importo',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _beneficiarioMeta = const VerificationMeta(
    'beneficiario',
  );
  @override
  late final GeneratedColumn<String> beneficiario = GeneratedColumn<String>(
    'beneficiario',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoriaIdMeta = const VerificationMeta(
    'categoriaId',
  );
  @override
  late final GeneratedColumn<String> categoriaId = GeneratedColumn<String>(
    'categoria_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categorie (id)',
    ),
  );
  static const VerificationMeta _notaMeta = const VerificationMeta('nota');
  @override
  late final GeneratedColumn<String> nota = GeneratedColumn<String>(
    'nota',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _riconciliataMeta = const VerificationMeta(
    'riconciliata',
  );
  @override
  late final GeneratedColumn<bool> riconciliata = GeneratedColumn<bool>(
    'riconciliata',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("riconciliata" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _trasferimentoIdMeta = const VerificationMeta(
    'trasferimentoId',
  );
  @override
  late final GeneratedColumn<String> trasferimentoId = GeneratedColumn<String>(
    'trasferimento_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _saldoInizialeMeta = const VerificationMeta(
    'saldoIniziale',
  );
  @override
  late final GeneratedColumn<bool> saldoIniziale = GeneratedColumn<bool>(
    'saldo_iniziale',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("saldo_iniziale" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _ricorrenzaIdMeta = const VerificationMeta(
    'ricorrenzaId',
  );
  @override
  late final GeneratedColumn<String> ricorrenzaId = GeneratedColumn<String>(
    'ricorrenza_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _meseSuccessivoMeta = const VerificationMeta(
    'meseSuccessivo',
  );
  @override
  late final GeneratedColumn<bool> meseSuccessivo = GeneratedColumn<bool>(
    'mese_successivo',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("mese_successivo" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _idEsternoMeta = const VerificationMeta(
    'idEsterno',
  );
  @override
  late final GeneratedColumn<String> idEsterno = GeneratedColumn<String>(
    'id_esterno',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    contoId,
    data,
    importo,
    beneficiario,
    categoriaId,
    nota,
    riconciliata,
    trasferimentoId,
    saldoIniziale,
    ricorrenzaId,
    meseSuccessivo,
    idEsterno,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'transazioni';
  @override
  VerificationContext validateIntegrity(
    Insertable<Transazione> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('conto_id')) {
      context.handle(
        _contoIdMeta,
        contoId.isAcceptableOrUnknown(data['conto_id']!, _contoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_contoIdMeta);
    }
    if (data.containsKey('importo')) {
      context.handle(
        _importoMeta,
        importo.isAcceptableOrUnknown(data['importo']!, _importoMeta),
      );
    } else if (isInserting) {
      context.missing(_importoMeta);
    }
    if (data.containsKey('beneficiario')) {
      context.handle(
        _beneficiarioMeta,
        beneficiario.isAcceptableOrUnknown(
          data['beneficiario']!,
          _beneficiarioMeta,
        ),
      );
    }
    if (data.containsKey('categoria_id')) {
      context.handle(
        _categoriaIdMeta,
        categoriaId.isAcceptableOrUnknown(
          data['categoria_id']!,
          _categoriaIdMeta,
        ),
      );
    }
    if (data.containsKey('nota')) {
      context.handle(
        _notaMeta,
        nota.isAcceptableOrUnknown(data['nota']!, _notaMeta),
      );
    }
    if (data.containsKey('riconciliata')) {
      context.handle(
        _riconciliataMeta,
        riconciliata.isAcceptableOrUnknown(
          data['riconciliata']!,
          _riconciliataMeta,
        ),
      );
    }
    if (data.containsKey('trasferimento_id')) {
      context.handle(
        _trasferimentoIdMeta,
        trasferimentoId.isAcceptableOrUnknown(
          data['trasferimento_id']!,
          _trasferimentoIdMeta,
        ),
      );
    }
    if (data.containsKey('saldo_iniziale')) {
      context.handle(
        _saldoInizialeMeta,
        saldoIniziale.isAcceptableOrUnknown(
          data['saldo_iniziale']!,
          _saldoInizialeMeta,
        ),
      );
    }
    if (data.containsKey('ricorrenza_id')) {
      context.handle(
        _ricorrenzaIdMeta,
        ricorrenzaId.isAcceptableOrUnknown(
          data['ricorrenza_id']!,
          _ricorrenzaIdMeta,
        ),
      );
    }
    if (data.containsKey('mese_successivo')) {
      context.handle(
        _meseSuccessivoMeta,
        meseSuccessivo.isAcceptableOrUnknown(
          data['mese_successivo']!,
          _meseSuccessivoMeta,
        ),
      );
    }
    if (data.containsKey('id_esterno')) {
      context.handle(
        _idEsternoMeta,
        idEsterno.isAcceptableOrUnknown(data['id_esterno']!, _idEsternoMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Transazione map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Transazione(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      contoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conto_id'],
      )!,
      data: $TransazioniTable.$converterdata.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}data'],
        )!,
      ),
      importo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}importo'],
      )!,
      beneficiario: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}beneficiario'],
      ),
      categoriaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}categoria_id'],
      ),
      nota: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nota'],
      ),
      riconciliata: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}riconciliata'],
      )!,
      trasferimentoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}trasferimento_id'],
      ),
      saldoIniziale: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}saldo_iniziale'],
      )!,
      ricorrenzaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ricorrenza_id'],
      ),
      meseSuccessivo: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}mese_successivo'],
      )!,
      idEsterno: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id_esterno'],
      ),
    );
  }

  @override
  $TransazioniTable createAlias(String alias) {
    return $TransazioniTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, String> $converterdata =
      const ConvertitoreGiorno();
}

class Transazione extends DataClass implements Insertable<Transazione> {
  final String id;
  final String contoId;

  /// Giorno di calendario, testo `AAAA-MM-GG` (`giorno.dart`).
  final DateTime data;

  /// Centesimi: negativi per le uscite, positivi per le entrate.
  final int importo;
  final String? beneficiario;

  /// Categoria di spesa. `null` per le entrate da assegnare e per i
  /// trasferimenti.
  final String? categoriaId;
  final String? nota;
  final bool riconciliata;

  /// Id comune alle due metà di un trasferimento tra conti.
  final String? trasferimentoId;

  /// Vero per il saldo con cui si apre un conto: va in "Da assegnare" come
  /// un'entrata, ma il Report non lo conta tra le entrate.
  final bool saldoIniziale;

  /// Ricorrenza che ha generato la transazione, se c'è. Non è una chiave
  /// esterna: eliminando la ricorrenza le transazioni già inserite restano.
  final String? ricorrenzaId;

  /// Per un'entrata da assegnare (senza categoria): vero se conta nel mese
  /// dopo quello della sua data, "Da assegnare: mese prossimo".
  final bool meseSuccessivo;

  /// Id del movimento della banca da cui viene (o a cui è stata abbinata),
  /// per non importarlo due volte (BANCHE.md, punto 5).
  final String? idEsterno;
  const Transazione({
    required this.id,
    required this.contoId,
    required this.data,
    required this.importo,
    this.beneficiario,
    this.categoriaId,
    this.nota,
    required this.riconciliata,
    this.trasferimentoId,
    required this.saldoIniziale,
    this.ricorrenzaId,
    required this.meseSuccessivo,
    this.idEsterno,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['conto_id'] = Variable<String>(contoId);
    {
      map['data'] = Variable<String>(
        $TransazioniTable.$converterdata.toSql(data),
      );
    }
    map['importo'] = Variable<int>(importo);
    if (!nullToAbsent || beneficiario != null) {
      map['beneficiario'] = Variable<String>(beneficiario);
    }
    if (!nullToAbsent || categoriaId != null) {
      map['categoria_id'] = Variable<String>(categoriaId);
    }
    if (!nullToAbsent || nota != null) {
      map['nota'] = Variable<String>(nota);
    }
    map['riconciliata'] = Variable<bool>(riconciliata);
    if (!nullToAbsent || trasferimentoId != null) {
      map['trasferimento_id'] = Variable<String>(trasferimentoId);
    }
    map['saldo_iniziale'] = Variable<bool>(saldoIniziale);
    if (!nullToAbsent || ricorrenzaId != null) {
      map['ricorrenza_id'] = Variable<String>(ricorrenzaId);
    }
    map['mese_successivo'] = Variable<bool>(meseSuccessivo);
    if (!nullToAbsent || idEsterno != null) {
      map['id_esterno'] = Variable<String>(idEsterno);
    }
    return map;
  }

  TransazioniCompanion toCompanion(bool nullToAbsent) {
    return TransazioniCompanion(
      id: Value(id),
      contoId: Value(contoId),
      data: Value(data),
      importo: Value(importo),
      beneficiario: beneficiario == null && nullToAbsent
          ? const Value.absent()
          : Value(beneficiario),
      categoriaId: categoriaId == null && nullToAbsent
          ? const Value.absent()
          : Value(categoriaId),
      nota: nota == null && nullToAbsent ? const Value.absent() : Value(nota),
      riconciliata: Value(riconciliata),
      trasferimentoId: trasferimentoId == null && nullToAbsent
          ? const Value.absent()
          : Value(trasferimentoId),
      saldoIniziale: Value(saldoIniziale),
      ricorrenzaId: ricorrenzaId == null && nullToAbsent
          ? const Value.absent()
          : Value(ricorrenzaId),
      meseSuccessivo: Value(meseSuccessivo),
      idEsterno: idEsterno == null && nullToAbsent
          ? const Value.absent()
          : Value(idEsterno),
    );
  }

  factory Transazione.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Transazione(
      id: serializer.fromJson<String>(json['id']),
      contoId: serializer.fromJson<String>(json['contoId']),
      data: serializer.fromJson<DateTime>(json['data']),
      importo: serializer.fromJson<int>(json['importo']),
      beneficiario: serializer.fromJson<String?>(json['beneficiario']),
      categoriaId: serializer.fromJson<String?>(json['categoriaId']),
      nota: serializer.fromJson<String?>(json['nota']),
      riconciliata: serializer.fromJson<bool>(json['riconciliata']),
      trasferimentoId: serializer.fromJson<String?>(json['trasferimentoId']),
      saldoIniziale: serializer.fromJson<bool>(json['saldoIniziale']),
      ricorrenzaId: serializer.fromJson<String?>(json['ricorrenzaId']),
      meseSuccessivo: serializer.fromJson<bool>(json['meseSuccessivo']),
      idEsterno: serializer.fromJson<String?>(json['idEsterno']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'contoId': serializer.toJson<String>(contoId),
      'data': serializer.toJson<DateTime>(data),
      'importo': serializer.toJson<int>(importo),
      'beneficiario': serializer.toJson<String?>(beneficiario),
      'categoriaId': serializer.toJson<String?>(categoriaId),
      'nota': serializer.toJson<String?>(nota),
      'riconciliata': serializer.toJson<bool>(riconciliata),
      'trasferimentoId': serializer.toJson<String?>(trasferimentoId),
      'saldoIniziale': serializer.toJson<bool>(saldoIniziale),
      'ricorrenzaId': serializer.toJson<String?>(ricorrenzaId),
      'meseSuccessivo': serializer.toJson<bool>(meseSuccessivo),
      'idEsterno': serializer.toJson<String?>(idEsterno),
    };
  }

  Transazione copyWith({
    String? id,
    String? contoId,
    DateTime? data,
    int? importo,
    Value<String?> beneficiario = const Value.absent(),
    Value<String?> categoriaId = const Value.absent(),
    Value<String?> nota = const Value.absent(),
    bool? riconciliata,
    Value<String?> trasferimentoId = const Value.absent(),
    bool? saldoIniziale,
    Value<String?> ricorrenzaId = const Value.absent(),
    bool? meseSuccessivo,
    Value<String?> idEsterno = const Value.absent(),
  }) => Transazione(
    id: id ?? this.id,
    contoId: contoId ?? this.contoId,
    data: data ?? this.data,
    importo: importo ?? this.importo,
    beneficiario: beneficiario.present ? beneficiario.value : this.beneficiario,
    categoriaId: categoriaId.present ? categoriaId.value : this.categoriaId,
    nota: nota.present ? nota.value : this.nota,
    riconciliata: riconciliata ?? this.riconciliata,
    trasferimentoId: trasferimentoId.present
        ? trasferimentoId.value
        : this.trasferimentoId,
    saldoIniziale: saldoIniziale ?? this.saldoIniziale,
    ricorrenzaId: ricorrenzaId.present ? ricorrenzaId.value : this.ricorrenzaId,
    meseSuccessivo: meseSuccessivo ?? this.meseSuccessivo,
    idEsterno: idEsterno.present ? idEsterno.value : this.idEsterno,
  );
  Transazione copyWithCompanion(TransazioniCompanion data) {
    return Transazione(
      id: data.id.present ? data.id.value : this.id,
      contoId: data.contoId.present ? data.contoId.value : this.contoId,
      data: data.data.present ? data.data.value : this.data,
      importo: data.importo.present ? data.importo.value : this.importo,
      beneficiario: data.beneficiario.present
          ? data.beneficiario.value
          : this.beneficiario,
      categoriaId: data.categoriaId.present
          ? data.categoriaId.value
          : this.categoriaId,
      nota: data.nota.present ? data.nota.value : this.nota,
      riconciliata: data.riconciliata.present
          ? data.riconciliata.value
          : this.riconciliata,
      trasferimentoId: data.trasferimentoId.present
          ? data.trasferimentoId.value
          : this.trasferimentoId,
      saldoIniziale: data.saldoIniziale.present
          ? data.saldoIniziale.value
          : this.saldoIniziale,
      ricorrenzaId: data.ricorrenzaId.present
          ? data.ricorrenzaId.value
          : this.ricorrenzaId,
      meseSuccessivo: data.meseSuccessivo.present
          ? data.meseSuccessivo.value
          : this.meseSuccessivo,
      idEsterno: data.idEsterno.present ? data.idEsterno.value : this.idEsterno,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Transazione(')
          ..write('id: $id, ')
          ..write('contoId: $contoId, ')
          ..write('data: $data, ')
          ..write('importo: $importo, ')
          ..write('beneficiario: $beneficiario, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('nota: $nota, ')
          ..write('riconciliata: $riconciliata, ')
          ..write('trasferimentoId: $trasferimentoId, ')
          ..write('saldoIniziale: $saldoIniziale, ')
          ..write('ricorrenzaId: $ricorrenzaId, ')
          ..write('meseSuccessivo: $meseSuccessivo, ')
          ..write('idEsterno: $idEsterno')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    contoId,
    data,
    importo,
    beneficiario,
    categoriaId,
    nota,
    riconciliata,
    trasferimentoId,
    saldoIniziale,
    ricorrenzaId,
    meseSuccessivo,
    idEsterno,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Transazione &&
          other.id == this.id &&
          other.contoId == this.contoId &&
          other.data == this.data &&
          other.importo == this.importo &&
          other.beneficiario == this.beneficiario &&
          other.categoriaId == this.categoriaId &&
          other.nota == this.nota &&
          other.riconciliata == this.riconciliata &&
          other.trasferimentoId == this.trasferimentoId &&
          other.saldoIniziale == this.saldoIniziale &&
          other.ricorrenzaId == this.ricorrenzaId &&
          other.meseSuccessivo == this.meseSuccessivo &&
          other.idEsterno == this.idEsterno);
}

class TransazioniCompanion extends UpdateCompanion<Transazione> {
  final Value<String> id;
  final Value<String> contoId;
  final Value<DateTime> data;
  final Value<int> importo;
  final Value<String?> beneficiario;
  final Value<String?> categoriaId;
  final Value<String?> nota;
  final Value<bool> riconciliata;
  final Value<String?> trasferimentoId;
  final Value<bool> saldoIniziale;
  final Value<String?> ricorrenzaId;
  final Value<bool> meseSuccessivo;
  final Value<String?> idEsterno;
  final Value<int> rowid;
  const TransazioniCompanion({
    this.id = const Value.absent(),
    this.contoId = const Value.absent(),
    this.data = const Value.absent(),
    this.importo = const Value.absent(),
    this.beneficiario = const Value.absent(),
    this.categoriaId = const Value.absent(),
    this.nota = const Value.absent(),
    this.riconciliata = const Value.absent(),
    this.trasferimentoId = const Value.absent(),
    this.saldoIniziale = const Value.absent(),
    this.ricorrenzaId = const Value.absent(),
    this.meseSuccessivo = const Value.absent(),
    this.idEsterno = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TransazioniCompanion.insert({
    required String id,
    required String contoId,
    required DateTime data,
    required int importo,
    this.beneficiario = const Value.absent(),
    this.categoriaId = const Value.absent(),
    this.nota = const Value.absent(),
    this.riconciliata = const Value.absent(),
    this.trasferimentoId = const Value.absent(),
    this.saldoIniziale = const Value.absent(),
    this.ricorrenzaId = const Value.absent(),
    this.meseSuccessivo = const Value.absent(),
    this.idEsterno = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       contoId = Value(contoId),
       data = Value(data),
       importo = Value(importo);
  static Insertable<Transazione> custom({
    Expression<String>? id,
    Expression<String>? contoId,
    Expression<String>? data,
    Expression<int>? importo,
    Expression<String>? beneficiario,
    Expression<String>? categoriaId,
    Expression<String>? nota,
    Expression<bool>? riconciliata,
    Expression<String>? trasferimentoId,
    Expression<bool>? saldoIniziale,
    Expression<String>? ricorrenzaId,
    Expression<bool>? meseSuccessivo,
    Expression<String>? idEsterno,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (contoId != null) 'conto_id': contoId,
      if (data != null) 'data': data,
      if (importo != null) 'importo': importo,
      if (beneficiario != null) 'beneficiario': beneficiario,
      if (categoriaId != null) 'categoria_id': categoriaId,
      if (nota != null) 'nota': nota,
      if (riconciliata != null) 'riconciliata': riconciliata,
      if (trasferimentoId != null) 'trasferimento_id': trasferimentoId,
      if (saldoIniziale != null) 'saldo_iniziale': saldoIniziale,
      if (ricorrenzaId != null) 'ricorrenza_id': ricorrenzaId,
      if (meseSuccessivo != null) 'mese_successivo': meseSuccessivo,
      if (idEsterno != null) 'id_esterno': idEsterno,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TransazioniCompanion copyWith({
    Value<String>? id,
    Value<String>? contoId,
    Value<DateTime>? data,
    Value<int>? importo,
    Value<String?>? beneficiario,
    Value<String?>? categoriaId,
    Value<String?>? nota,
    Value<bool>? riconciliata,
    Value<String?>? trasferimentoId,
    Value<bool>? saldoIniziale,
    Value<String?>? ricorrenzaId,
    Value<bool>? meseSuccessivo,
    Value<String?>? idEsterno,
    Value<int>? rowid,
  }) {
    return TransazioniCompanion(
      id: id ?? this.id,
      contoId: contoId ?? this.contoId,
      data: data ?? this.data,
      importo: importo ?? this.importo,
      beneficiario: beneficiario ?? this.beneficiario,
      categoriaId: categoriaId ?? this.categoriaId,
      nota: nota ?? this.nota,
      riconciliata: riconciliata ?? this.riconciliata,
      trasferimentoId: trasferimentoId ?? this.trasferimentoId,
      saldoIniziale: saldoIniziale ?? this.saldoIniziale,
      ricorrenzaId: ricorrenzaId ?? this.ricorrenzaId,
      meseSuccessivo: meseSuccessivo ?? this.meseSuccessivo,
      idEsterno: idEsterno ?? this.idEsterno,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (contoId.present) {
      map['conto_id'] = Variable<String>(contoId.value);
    }
    if (data.present) {
      map['data'] = Variable<String>(
        $TransazioniTable.$converterdata.toSql(data.value),
      );
    }
    if (importo.present) {
      map['importo'] = Variable<int>(importo.value);
    }
    if (beneficiario.present) {
      map['beneficiario'] = Variable<String>(beneficiario.value);
    }
    if (categoriaId.present) {
      map['categoria_id'] = Variable<String>(categoriaId.value);
    }
    if (nota.present) {
      map['nota'] = Variable<String>(nota.value);
    }
    if (riconciliata.present) {
      map['riconciliata'] = Variable<bool>(riconciliata.value);
    }
    if (trasferimentoId.present) {
      map['trasferimento_id'] = Variable<String>(trasferimentoId.value);
    }
    if (saldoIniziale.present) {
      map['saldo_iniziale'] = Variable<bool>(saldoIniziale.value);
    }
    if (ricorrenzaId.present) {
      map['ricorrenza_id'] = Variable<String>(ricorrenzaId.value);
    }
    if (meseSuccessivo.present) {
      map['mese_successivo'] = Variable<bool>(meseSuccessivo.value);
    }
    if (idEsterno.present) {
      map['id_esterno'] = Variable<String>(idEsterno.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TransazioniCompanion(')
          ..write('id: $id, ')
          ..write('contoId: $contoId, ')
          ..write('data: $data, ')
          ..write('importo: $importo, ')
          ..write('beneficiario: $beneficiario, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('nota: $nota, ')
          ..write('riconciliata: $riconciliata, ')
          ..write('trasferimentoId: $trasferimentoId, ')
          ..write('saldoIniziale: $saldoIniziale, ')
          ..write('ricorrenzaId: $ricorrenzaId, ')
          ..write('meseSuccessivo: $meseSuccessivo, ')
          ..write('idEsterno: $idEsterno, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PartiTransazioneTable extends PartiTransazione
    with TableInfo<$PartiTransazioneTable, ParteTransazione> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PartiTransazioneTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _transazioneIdMeta = const VerificationMeta(
    'transazioneId',
  );
  @override
  late final GeneratedColumn<String> transazioneId = GeneratedColumn<String>(
    'transazione_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES transazioni (id) ON DELETE CASCADE DEFERRABLE INITIALLY DEFERRED',
    ),
  );
  static const VerificationMeta _categoriaIdMeta = const VerificationMeta(
    'categoriaId',
  );
  @override
  late final GeneratedColumn<String> categoriaId = GeneratedColumn<String>(
    'categoria_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categorie (id)',
    ),
  );
  static const VerificationMeta _importoMeta = const VerificationMeta(
    'importo',
  );
  @override
  late final GeneratedColumn<int> importo = GeneratedColumn<int>(
    'importo',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _notaMeta = const VerificationMeta('nota');
  @override
  late final GeneratedColumn<String> nota = GeneratedColumn<String>(
    'nota',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    transazioneId,
    categoriaId,
    importo,
    nota,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'parti_transazione';
  @override
  VerificationContext validateIntegrity(
    Insertable<ParteTransazione> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('transazione_id')) {
      context.handle(
        _transazioneIdMeta,
        transazioneId.isAcceptableOrUnknown(
          data['transazione_id']!,
          _transazioneIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_transazioneIdMeta);
    }
    if (data.containsKey('categoria_id')) {
      context.handle(
        _categoriaIdMeta,
        categoriaId.isAcceptableOrUnknown(
          data['categoria_id']!,
          _categoriaIdMeta,
        ),
      );
    }
    if (data.containsKey('importo')) {
      context.handle(
        _importoMeta,
        importo.isAcceptableOrUnknown(data['importo']!, _importoMeta),
      );
    } else if (isInserting) {
      context.missing(_importoMeta);
    }
    if (data.containsKey('nota')) {
      context.handle(
        _notaMeta,
        nota.isAcceptableOrUnknown(data['nota']!, _notaMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ParteTransazione map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ParteTransazione(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      transazioneId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transazione_id'],
      )!,
      categoriaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}categoria_id'],
      ),
      importo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}importo'],
      )!,
      nota: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nota'],
      ),
    );
  }

  @override
  $PartiTransazioneTable createAlias(String alias) {
    return $PartiTransazioneTable(attachedDatabase, alias);
  }
}

class ParteTransazione extends DataClass
    implements Insertable<ParteTransazione> {
  final String id;

  /// Eliminando la transazione se ne vanno anche le parti. Il controllo è
  /// rimandato alla fine dell'operazione: così l'annulla può rimettere le
  /// righe in qualunque ordine.
  final String transazioneId;

  /// L'app scrive sempre una categoria; resta nulla solo se la categoria è
  /// stata eliminata su un altro dispositivo.
  final String? categoriaId;

  /// Centesimi, con il segno della transazione.
  final int importo;
  final String? nota;
  const ParteTransazione({
    required this.id,
    required this.transazioneId,
    this.categoriaId,
    required this.importo,
    this.nota,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['transazione_id'] = Variable<String>(transazioneId);
    if (!nullToAbsent || categoriaId != null) {
      map['categoria_id'] = Variable<String>(categoriaId);
    }
    map['importo'] = Variable<int>(importo);
    if (!nullToAbsent || nota != null) {
      map['nota'] = Variable<String>(nota);
    }
    return map;
  }

  PartiTransazioneCompanion toCompanion(bool nullToAbsent) {
    return PartiTransazioneCompanion(
      id: Value(id),
      transazioneId: Value(transazioneId),
      categoriaId: categoriaId == null && nullToAbsent
          ? const Value.absent()
          : Value(categoriaId),
      importo: Value(importo),
      nota: nota == null && nullToAbsent ? const Value.absent() : Value(nota),
    );
  }

  factory ParteTransazione.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ParteTransazione(
      id: serializer.fromJson<String>(json['id']),
      transazioneId: serializer.fromJson<String>(json['transazioneId']),
      categoriaId: serializer.fromJson<String?>(json['categoriaId']),
      importo: serializer.fromJson<int>(json['importo']),
      nota: serializer.fromJson<String?>(json['nota']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'transazioneId': serializer.toJson<String>(transazioneId),
      'categoriaId': serializer.toJson<String?>(categoriaId),
      'importo': serializer.toJson<int>(importo),
      'nota': serializer.toJson<String?>(nota),
    };
  }

  ParteTransazione copyWith({
    String? id,
    String? transazioneId,
    Value<String?> categoriaId = const Value.absent(),
    int? importo,
    Value<String?> nota = const Value.absent(),
  }) => ParteTransazione(
    id: id ?? this.id,
    transazioneId: transazioneId ?? this.transazioneId,
    categoriaId: categoriaId.present ? categoriaId.value : this.categoriaId,
    importo: importo ?? this.importo,
    nota: nota.present ? nota.value : this.nota,
  );
  ParteTransazione copyWithCompanion(PartiTransazioneCompanion data) {
    return ParteTransazione(
      id: data.id.present ? data.id.value : this.id,
      transazioneId: data.transazioneId.present
          ? data.transazioneId.value
          : this.transazioneId,
      categoriaId: data.categoriaId.present
          ? data.categoriaId.value
          : this.categoriaId,
      importo: data.importo.present ? data.importo.value : this.importo,
      nota: data.nota.present ? data.nota.value : this.nota,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ParteTransazione(')
          ..write('id: $id, ')
          ..write('transazioneId: $transazioneId, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('importo: $importo, ')
          ..write('nota: $nota')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, transazioneId, categoriaId, importo, nota);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ParteTransazione &&
          other.id == this.id &&
          other.transazioneId == this.transazioneId &&
          other.categoriaId == this.categoriaId &&
          other.importo == this.importo &&
          other.nota == this.nota);
}

class PartiTransazioneCompanion extends UpdateCompanion<ParteTransazione> {
  final Value<String> id;
  final Value<String> transazioneId;
  final Value<String?> categoriaId;
  final Value<int> importo;
  final Value<String?> nota;
  final Value<int> rowid;
  const PartiTransazioneCompanion({
    this.id = const Value.absent(),
    this.transazioneId = const Value.absent(),
    this.categoriaId = const Value.absent(),
    this.importo = const Value.absent(),
    this.nota = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PartiTransazioneCompanion.insert({
    required String id,
    required String transazioneId,
    this.categoriaId = const Value.absent(),
    required int importo,
    this.nota = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       transazioneId = Value(transazioneId),
       importo = Value(importo);
  static Insertable<ParteTransazione> custom({
    Expression<String>? id,
    Expression<String>? transazioneId,
    Expression<String>? categoriaId,
    Expression<int>? importo,
    Expression<String>? nota,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (transazioneId != null) 'transazione_id': transazioneId,
      if (categoriaId != null) 'categoria_id': categoriaId,
      if (importo != null) 'importo': importo,
      if (nota != null) 'nota': nota,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PartiTransazioneCompanion copyWith({
    Value<String>? id,
    Value<String>? transazioneId,
    Value<String?>? categoriaId,
    Value<int>? importo,
    Value<String?>? nota,
    Value<int>? rowid,
  }) {
    return PartiTransazioneCompanion(
      id: id ?? this.id,
      transazioneId: transazioneId ?? this.transazioneId,
      categoriaId: categoriaId ?? this.categoriaId,
      importo: importo ?? this.importo,
      nota: nota ?? this.nota,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (transazioneId.present) {
      map['transazione_id'] = Variable<String>(transazioneId.value);
    }
    if (categoriaId.present) {
      map['categoria_id'] = Variable<String>(categoriaId.value);
    }
    if (importo.present) {
      map['importo'] = Variable<int>(importo.value);
    }
    if (nota.present) {
      map['nota'] = Variable<String>(nota.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PartiTransazioneCompanion(')
          ..write('id: $id, ')
          ..write('transazioneId: $transazioneId, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('importo: $importo, ')
          ..write('nota: $nota, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RicorrenzeTable extends Ricorrenze
    with TableInfo<$RicorrenzeTable, Ricorrenza> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RicorrenzeTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<TipoMovimento, String> tipo =
      GeneratedColumn<String>(
        'tipo',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<TipoMovimento>($RicorrenzeTable.$convertertipo);
  static const VerificationMeta _importoMeta = const VerificationMeta(
    'importo',
  );
  @override
  late final GeneratedColumn<int> importo = GeneratedColumn<int>(
    'importo',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contoIdMeta = const VerificationMeta(
    'contoId',
  );
  @override
  late final GeneratedColumn<String> contoId = GeneratedColumn<String>(
    'conto_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES conti (id)',
    ),
  );
  static const VerificationMeta _versoContoIdMeta = const VerificationMeta(
    'versoContoId',
  );
  @override
  late final GeneratedColumn<String> versoContoId = GeneratedColumn<String>(
    'verso_conto_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES conti (id)',
    ),
  );
  static const VerificationMeta _beneficiarioMeta = const VerificationMeta(
    'beneficiario',
  );
  @override
  late final GeneratedColumn<String> beneficiario = GeneratedColumn<String>(
    'beneficiario',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoriaIdMeta = const VerificationMeta(
    'categoriaId',
  );
  @override
  late final GeneratedColumn<String> categoriaId = GeneratedColumn<String>(
    'categoria_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categorie (id)',
    ),
  );
  static const VerificationMeta _notaMeta = const VerificationMeta('nota');
  @override
  late final GeneratedColumn<String> nota = GeneratedColumn<String>(
    'nota',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<Frequenza, String> frequenza =
      GeneratedColumn<String>(
        'frequenza',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<Frequenza>($RicorrenzeTable.$converterfrequenza);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, String> inizio =
      GeneratedColumn<String>(
        'inizio',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($RicorrenzeTable.$converterinizio);
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, String> fine =
      GeneratedColumn<String>(
        'fine',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($RicorrenzeTable.$converterfinen);
  static const VerificationMeta _generateMeta = const VerificationMeta(
    'generate',
  );
  @override
  late final GeneratedColumn<int> generate = GeneratedColumn<int>(
    'generate',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _automaticaMeta = const VerificationMeta(
    'automatica',
  );
  @override
  late final GeneratedColumn<bool> automatica = GeneratedColumn<bool>(
    'automatica',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("automatica" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _meseSuccessivoMeta = const VerificationMeta(
    'meseSuccessivo',
  );
  @override
  late final GeneratedColumn<bool> meseSuccessivo = GeneratedColumn<bool>(
    'mese_successivo',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("mese_successivo" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _inPausaMeta = const VerificationMeta(
    'inPausa',
  );
  @override
  late final GeneratedColumn<bool> inPausa = GeneratedColumn<bool>(
    'in_pausa',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("in_pausa" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _importoDaBancaMeta = const VerificationMeta(
    'importoDaBanca',
  );
  @override
  late final GeneratedColumn<bool> importoDaBanca = GeneratedColumn<bool>(
    'importo_da_banca',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("importo_da_banca" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    tipo,
    importo,
    contoId,
    versoContoId,
    beneficiario,
    categoriaId,
    nota,
    frequenza,
    inizio,
    fine,
    generate,
    automatica,
    meseSuccessivo,
    inPausa,
    importoDaBanca,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ricorrenze';
  @override
  VerificationContext validateIntegrity(
    Insertable<Ricorrenza> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('importo')) {
      context.handle(
        _importoMeta,
        importo.isAcceptableOrUnknown(data['importo']!, _importoMeta),
      );
    } else if (isInserting) {
      context.missing(_importoMeta);
    }
    if (data.containsKey('conto_id')) {
      context.handle(
        _contoIdMeta,
        contoId.isAcceptableOrUnknown(data['conto_id']!, _contoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_contoIdMeta);
    }
    if (data.containsKey('verso_conto_id')) {
      context.handle(
        _versoContoIdMeta,
        versoContoId.isAcceptableOrUnknown(
          data['verso_conto_id']!,
          _versoContoIdMeta,
        ),
      );
    }
    if (data.containsKey('beneficiario')) {
      context.handle(
        _beneficiarioMeta,
        beneficiario.isAcceptableOrUnknown(
          data['beneficiario']!,
          _beneficiarioMeta,
        ),
      );
    }
    if (data.containsKey('categoria_id')) {
      context.handle(
        _categoriaIdMeta,
        categoriaId.isAcceptableOrUnknown(
          data['categoria_id']!,
          _categoriaIdMeta,
        ),
      );
    }
    if (data.containsKey('nota')) {
      context.handle(
        _notaMeta,
        nota.isAcceptableOrUnknown(data['nota']!, _notaMeta),
      );
    }
    if (data.containsKey('generate')) {
      context.handle(
        _generateMeta,
        generate.isAcceptableOrUnknown(data['generate']!, _generateMeta),
      );
    }
    if (data.containsKey('automatica')) {
      context.handle(
        _automaticaMeta,
        automatica.isAcceptableOrUnknown(data['automatica']!, _automaticaMeta),
      );
    }
    if (data.containsKey('mese_successivo')) {
      context.handle(
        _meseSuccessivoMeta,
        meseSuccessivo.isAcceptableOrUnknown(
          data['mese_successivo']!,
          _meseSuccessivoMeta,
        ),
      );
    }
    if (data.containsKey('in_pausa')) {
      context.handle(
        _inPausaMeta,
        inPausa.isAcceptableOrUnknown(data['in_pausa']!, _inPausaMeta),
      );
    }
    if (data.containsKey('importo_da_banca')) {
      context.handle(
        _importoDaBancaMeta,
        importoDaBanca.isAcceptableOrUnknown(
          data['importo_da_banca']!,
          _importoDaBancaMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Ricorrenza map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Ricorrenza(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      tipo: $RicorrenzeTable.$convertertipo.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}tipo'],
        )!,
      ),
      importo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}importo'],
      )!,
      contoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conto_id'],
      )!,
      versoContoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}verso_conto_id'],
      ),
      beneficiario: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}beneficiario'],
      ),
      categoriaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}categoria_id'],
      ),
      nota: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}nota'],
      ),
      frequenza: $RicorrenzeTable.$converterfrequenza.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}frequenza'],
        )!,
      ),
      inizio: $RicorrenzeTable.$converterinizio.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}inizio'],
        )!,
      ),
      fine: $RicorrenzeTable.$converterfinen.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}fine'],
        ),
      ),
      generate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}generate'],
      )!,
      automatica: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}automatica'],
      )!,
      meseSuccessivo: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}mese_successivo'],
      )!,
      inPausa: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}in_pausa'],
      )!,
      importoDaBanca: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}importo_da_banca'],
      )!,
    );
  }

  @override
  $RicorrenzeTable createAlias(String alias) {
    return $RicorrenzeTable(attachedDatabase, alias);
  }

  static JsonTypeConverter2<TipoMovimento, String, String> $convertertipo =
      const EnumNameConverter<TipoMovimento>(TipoMovimento.values);
  static JsonTypeConverter2<Frequenza, String, String> $converterfrequenza =
      const EnumNameConverter<Frequenza>(Frequenza.values);
  static TypeConverter<DateTime, String> $converterinizio =
      const ConvertitoreGiorno();
  static TypeConverter<DateTime, String> $converterfine =
      const ConvertitoreGiorno();
  static TypeConverter<DateTime?, String?> $converterfinen =
      NullAwareTypeConverter.wrap($converterfine);
}

class Ricorrenza extends DataClass implements Insertable<Ricorrenza> {
  final String id;
  final TipoMovimento tipo;

  /// Centesimi, sempre positivi: il segno dipende da [tipo]. Zero vuol dire
  /// "importo variabile": si scrive a ogni conferma (lo stipendio, le
  /// bollette).
  final int importo;
  final String contoId;

  /// Conto di arrivo, solo per i trasferimenti.
  final String? versoContoId;
  final String? beneficiario;
  final String? categoriaId;
  final String? nota;
  final Frequenza frequenza;

  /// Prima scadenza della serie; le altre si contano da qui.
  final DateTime inizio;

  /// Ultimo giorno in cui può cadere una scadenza, se la serie finisce.
  final DateTime? fine;

  /// Scadenze già preparate (o inserite), contate da [inizio].
  final int generate;

  /// Se vero, alla scadenza la transazione entra da sola nel registro;
  /// altrimenti va tra quelle da confermare.
  final bool automatica;

  /// Senza categoria: le transazioni inserite valgono per il mese dopo la
  /// loro data (vedi [Transazioni.meseSuccessivo]).
  final bool meseSuccessivo;

  /// In pausa: le scadenze non si preparano e non contano nelle previsioni.
  /// Alla ripresa le volte passate nel frattempo si saltano (schema 15).
  final bool inPausa;

  /// Importo variabile preso dalla banca (schema 19): senza [importo], la
  /// ricorrente non inserisce un promemoria a zero; quando lo scarico porta
  /// un movimento dello stesso conto e segno entro [giorniAbbinamento]
  /// giorni dalla scadenza, la transazione nasce con l'importo reale della
  /// banca. Se la banca non lo porta, resta la scadenza da confermare.
  final bool importoDaBanca;
  const Ricorrenza({
    required this.id,
    required this.tipo,
    required this.importo,
    required this.contoId,
    this.versoContoId,
    this.beneficiario,
    this.categoriaId,
    this.nota,
    required this.frequenza,
    required this.inizio,
    this.fine,
    required this.generate,
    required this.automatica,
    required this.meseSuccessivo,
    required this.inPausa,
    required this.importoDaBanca,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    {
      map['tipo'] = Variable<String>(
        $RicorrenzeTable.$convertertipo.toSql(tipo),
      );
    }
    map['importo'] = Variable<int>(importo);
    map['conto_id'] = Variable<String>(contoId);
    if (!nullToAbsent || versoContoId != null) {
      map['verso_conto_id'] = Variable<String>(versoContoId);
    }
    if (!nullToAbsent || beneficiario != null) {
      map['beneficiario'] = Variable<String>(beneficiario);
    }
    if (!nullToAbsent || categoriaId != null) {
      map['categoria_id'] = Variable<String>(categoriaId);
    }
    if (!nullToAbsent || nota != null) {
      map['nota'] = Variable<String>(nota);
    }
    {
      map['frequenza'] = Variable<String>(
        $RicorrenzeTable.$converterfrequenza.toSql(frequenza),
      );
    }
    {
      map['inizio'] = Variable<String>(
        $RicorrenzeTable.$converterinizio.toSql(inizio),
      );
    }
    if (!nullToAbsent || fine != null) {
      map['fine'] = Variable<String>(
        $RicorrenzeTable.$converterfinen.toSql(fine),
      );
    }
    map['generate'] = Variable<int>(generate);
    map['automatica'] = Variable<bool>(automatica);
    map['mese_successivo'] = Variable<bool>(meseSuccessivo);
    map['in_pausa'] = Variable<bool>(inPausa);
    map['importo_da_banca'] = Variable<bool>(importoDaBanca);
    return map;
  }

  RicorrenzeCompanion toCompanion(bool nullToAbsent) {
    return RicorrenzeCompanion(
      id: Value(id),
      tipo: Value(tipo),
      importo: Value(importo),
      contoId: Value(contoId),
      versoContoId: versoContoId == null && nullToAbsent
          ? const Value.absent()
          : Value(versoContoId),
      beneficiario: beneficiario == null && nullToAbsent
          ? const Value.absent()
          : Value(beneficiario),
      categoriaId: categoriaId == null && nullToAbsent
          ? const Value.absent()
          : Value(categoriaId),
      nota: nota == null && nullToAbsent ? const Value.absent() : Value(nota),
      frequenza: Value(frequenza),
      inizio: Value(inizio),
      fine: fine == null && nullToAbsent ? const Value.absent() : Value(fine),
      generate: Value(generate),
      automatica: Value(automatica),
      meseSuccessivo: Value(meseSuccessivo),
      inPausa: Value(inPausa),
      importoDaBanca: Value(importoDaBanca),
    );
  }

  factory Ricorrenza.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Ricorrenza(
      id: serializer.fromJson<String>(json['id']),
      tipo: $RicorrenzeTable.$convertertipo.fromJson(
        serializer.fromJson<String>(json['tipo']),
      ),
      importo: serializer.fromJson<int>(json['importo']),
      contoId: serializer.fromJson<String>(json['contoId']),
      versoContoId: serializer.fromJson<String?>(json['versoContoId']),
      beneficiario: serializer.fromJson<String?>(json['beneficiario']),
      categoriaId: serializer.fromJson<String?>(json['categoriaId']),
      nota: serializer.fromJson<String?>(json['nota']),
      frequenza: $RicorrenzeTable.$converterfrequenza.fromJson(
        serializer.fromJson<String>(json['frequenza']),
      ),
      inizio: serializer.fromJson<DateTime>(json['inizio']),
      fine: serializer.fromJson<DateTime?>(json['fine']),
      generate: serializer.fromJson<int>(json['generate']),
      automatica: serializer.fromJson<bool>(json['automatica']),
      meseSuccessivo: serializer.fromJson<bool>(json['meseSuccessivo']),
      inPausa: serializer.fromJson<bool>(json['inPausa']),
      importoDaBanca: serializer.fromJson<bool>(json['importoDaBanca']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'tipo': serializer.toJson<String>(
        $RicorrenzeTable.$convertertipo.toJson(tipo),
      ),
      'importo': serializer.toJson<int>(importo),
      'contoId': serializer.toJson<String>(contoId),
      'versoContoId': serializer.toJson<String?>(versoContoId),
      'beneficiario': serializer.toJson<String?>(beneficiario),
      'categoriaId': serializer.toJson<String?>(categoriaId),
      'nota': serializer.toJson<String?>(nota),
      'frequenza': serializer.toJson<String>(
        $RicorrenzeTable.$converterfrequenza.toJson(frequenza),
      ),
      'inizio': serializer.toJson<DateTime>(inizio),
      'fine': serializer.toJson<DateTime?>(fine),
      'generate': serializer.toJson<int>(generate),
      'automatica': serializer.toJson<bool>(automatica),
      'meseSuccessivo': serializer.toJson<bool>(meseSuccessivo),
      'inPausa': serializer.toJson<bool>(inPausa),
      'importoDaBanca': serializer.toJson<bool>(importoDaBanca),
    };
  }

  Ricorrenza copyWith({
    String? id,
    TipoMovimento? tipo,
    int? importo,
    String? contoId,
    Value<String?> versoContoId = const Value.absent(),
    Value<String?> beneficiario = const Value.absent(),
    Value<String?> categoriaId = const Value.absent(),
    Value<String?> nota = const Value.absent(),
    Frequenza? frequenza,
    DateTime? inizio,
    Value<DateTime?> fine = const Value.absent(),
    int? generate,
    bool? automatica,
    bool? meseSuccessivo,
    bool? inPausa,
    bool? importoDaBanca,
  }) => Ricorrenza(
    id: id ?? this.id,
    tipo: tipo ?? this.tipo,
    importo: importo ?? this.importo,
    contoId: contoId ?? this.contoId,
    versoContoId: versoContoId.present ? versoContoId.value : this.versoContoId,
    beneficiario: beneficiario.present ? beneficiario.value : this.beneficiario,
    categoriaId: categoriaId.present ? categoriaId.value : this.categoriaId,
    nota: nota.present ? nota.value : this.nota,
    frequenza: frequenza ?? this.frequenza,
    inizio: inizio ?? this.inizio,
    fine: fine.present ? fine.value : this.fine,
    generate: generate ?? this.generate,
    automatica: automatica ?? this.automatica,
    meseSuccessivo: meseSuccessivo ?? this.meseSuccessivo,
    inPausa: inPausa ?? this.inPausa,
    importoDaBanca: importoDaBanca ?? this.importoDaBanca,
  );
  Ricorrenza copyWithCompanion(RicorrenzeCompanion data) {
    return Ricorrenza(
      id: data.id.present ? data.id.value : this.id,
      tipo: data.tipo.present ? data.tipo.value : this.tipo,
      importo: data.importo.present ? data.importo.value : this.importo,
      contoId: data.contoId.present ? data.contoId.value : this.contoId,
      versoContoId: data.versoContoId.present
          ? data.versoContoId.value
          : this.versoContoId,
      beneficiario: data.beneficiario.present
          ? data.beneficiario.value
          : this.beneficiario,
      categoriaId: data.categoriaId.present
          ? data.categoriaId.value
          : this.categoriaId,
      nota: data.nota.present ? data.nota.value : this.nota,
      frequenza: data.frequenza.present ? data.frequenza.value : this.frequenza,
      inizio: data.inizio.present ? data.inizio.value : this.inizio,
      fine: data.fine.present ? data.fine.value : this.fine,
      generate: data.generate.present ? data.generate.value : this.generate,
      automatica: data.automatica.present
          ? data.automatica.value
          : this.automatica,
      meseSuccessivo: data.meseSuccessivo.present
          ? data.meseSuccessivo.value
          : this.meseSuccessivo,
      inPausa: data.inPausa.present ? data.inPausa.value : this.inPausa,
      importoDaBanca: data.importoDaBanca.present
          ? data.importoDaBanca.value
          : this.importoDaBanca,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Ricorrenza(')
          ..write('id: $id, ')
          ..write('tipo: $tipo, ')
          ..write('importo: $importo, ')
          ..write('contoId: $contoId, ')
          ..write('versoContoId: $versoContoId, ')
          ..write('beneficiario: $beneficiario, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('nota: $nota, ')
          ..write('frequenza: $frequenza, ')
          ..write('inizio: $inizio, ')
          ..write('fine: $fine, ')
          ..write('generate: $generate, ')
          ..write('automatica: $automatica, ')
          ..write('meseSuccessivo: $meseSuccessivo, ')
          ..write('inPausa: $inPausa, ')
          ..write('importoDaBanca: $importoDaBanca')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    tipo,
    importo,
    contoId,
    versoContoId,
    beneficiario,
    categoriaId,
    nota,
    frequenza,
    inizio,
    fine,
    generate,
    automatica,
    meseSuccessivo,
    inPausa,
    importoDaBanca,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Ricorrenza &&
          other.id == this.id &&
          other.tipo == this.tipo &&
          other.importo == this.importo &&
          other.contoId == this.contoId &&
          other.versoContoId == this.versoContoId &&
          other.beneficiario == this.beneficiario &&
          other.categoriaId == this.categoriaId &&
          other.nota == this.nota &&
          other.frequenza == this.frequenza &&
          other.inizio == this.inizio &&
          other.fine == this.fine &&
          other.generate == this.generate &&
          other.automatica == this.automatica &&
          other.meseSuccessivo == this.meseSuccessivo &&
          other.inPausa == this.inPausa &&
          other.importoDaBanca == this.importoDaBanca);
}

class RicorrenzeCompanion extends UpdateCompanion<Ricorrenza> {
  final Value<String> id;
  final Value<TipoMovimento> tipo;
  final Value<int> importo;
  final Value<String> contoId;
  final Value<String?> versoContoId;
  final Value<String?> beneficiario;
  final Value<String?> categoriaId;
  final Value<String?> nota;
  final Value<Frequenza> frequenza;
  final Value<DateTime> inizio;
  final Value<DateTime?> fine;
  final Value<int> generate;
  final Value<bool> automatica;
  final Value<bool> meseSuccessivo;
  final Value<bool> inPausa;
  final Value<bool> importoDaBanca;
  final Value<int> rowid;
  const RicorrenzeCompanion({
    this.id = const Value.absent(),
    this.tipo = const Value.absent(),
    this.importo = const Value.absent(),
    this.contoId = const Value.absent(),
    this.versoContoId = const Value.absent(),
    this.beneficiario = const Value.absent(),
    this.categoriaId = const Value.absent(),
    this.nota = const Value.absent(),
    this.frequenza = const Value.absent(),
    this.inizio = const Value.absent(),
    this.fine = const Value.absent(),
    this.generate = const Value.absent(),
    this.automatica = const Value.absent(),
    this.meseSuccessivo = const Value.absent(),
    this.inPausa = const Value.absent(),
    this.importoDaBanca = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RicorrenzeCompanion.insert({
    required String id,
    required TipoMovimento tipo,
    required int importo,
    required String contoId,
    this.versoContoId = const Value.absent(),
    this.beneficiario = const Value.absent(),
    this.categoriaId = const Value.absent(),
    this.nota = const Value.absent(),
    required Frequenza frequenza,
    required DateTime inizio,
    this.fine = const Value.absent(),
    this.generate = const Value.absent(),
    this.automatica = const Value.absent(),
    this.meseSuccessivo = const Value.absent(),
    this.inPausa = const Value.absent(),
    this.importoDaBanca = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       tipo = Value(tipo),
       importo = Value(importo),
       contoId = Value(contoId),
       frequenza = Value(frequenza),
       inizio = Value(inizio);
  static Insertable<Ricorrenza> custom({
    Expression<String>? id,
    Expression<String>? tipo,
    Expression<int>? importo,
    Expression<String>? contoId,
    Expression<String>? versoContoId,
    Expression<String>? beneficiario,
    Expression<String>? categoriaId,
    Expression<String>? nota,
    Expression<String>? frequenza,
    Expression<String>? inizio,
    Expression<String>? fine,
    Expression<int>? generate,
    Expression<bool>? automatica,
    Expression<bool>? meseSuccessivo,
    Expression<bool>? inPausa,
    Expression<bool>? importoDaBanca,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (tipo != null) 'tipo': tipo,
      if (importo != null) 'importo': importo,
      if (contoId != null) 'conto_id': contoId,
      if (versoContoId != null) 'verso_conto_id': versoContoId,
      if (beneficiario != null) 'beneficiario': beneficiario,
      if (categoriaId != null) 'categoria_id': categoriaId,
      if (nota != null) 'nota': nota,
      if (frequenza != null) 'frequenza': frequenza,
      if (inizio != null) 'inizio': inizio,
      if (fine != null) 'fine': fine,
      if (generate != null) 'generate': generate,
      if (automatica != null) 'automatica': automatica,
      if (meseSuccessivo != null) 'mese_successivo': meseSuccessivo,
      if (inPausa != null) 'in_pausa': inPausa,
      if (importoDaBanca != null) 'importo_da_banca': importoDaBanca,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RicorrenzeCompanion copyWith({
    Value<String>? id,
    Value<TipoMovimento>? tipo,
    Value<int>? importo,
    Value<String>? contoId,
    Value<String?>? versoContoId,
    Value<String?>? beneficiario,
    Value<String?>? categoriaId,
    Value<String?>? nota,
    Value<Frequenza>? frequenza,
    Value<DateTime>? inizio,
    Value<DateTime?>? fine,
    Value<int>? generate,
    Value<bool>? automatica,
    Value<bool>? meseSuccessivo,
    Value<bool>? inPausa,
    Value<bool>? importoDaBanca,
    Value<int>? rowid,
  }) {
    return RicorrenzeCompanion(
      id: id ?? this.id,
      tipo: tipo ?? this.tipo,
      importo: importo ?? this.importo,
      contoId: contoId ?? this.contoId,
      versoContoId: versoContoId ?? this.versoContoId,
      beneficiario: beneficiario ?? this.beneficiario,
      categoriaId: categoriaId ?? this.categoriaId,
      nota: nota ?? this.nota,
      frequenza: frequenza ?? this.frequenza,
      inizio: inizio ?? this.inizio,
      fine: fine ?? this.fine,
      generate: generate ?? this.generate,
      automatica: automatica ?? this.automatica,
      meseSuccessivo: meseSuccessivo ?? this.meseSuccessivo,
      inPausa: inPausa ?? this.inPausa,
      importoDaBanca: importoDaBanca ?? this.importoDaBanca,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (tipo.present) {
      map['tipo'] = Variable<String>(
        $RicorrenzeTable.$convertertipo.toSql(tipo.value),
      );
    }
    if (importo.present) {
      map['importo'] = Variable<int>(importo.value);
    }
    if (contoId.present) {
      map['conto_id'] = Variable<String>(contoId.value);
    }
    if (versoContoId.present) {
      map['verso_conto_id'] = Variable<String>(versoContoId.value);
    }
    if (beneficiario.present) {
      map['beneficiario'] = Variable<String>(beneficiario.value);
    }
    if (categoriaId.present) {
      map['categoria_id'] = Variable<String>(categoriaId.value);
    }
    if (nota.present) {
      map['nota'] = Variable<String>(nota.value);
    }
    if (frequenza.present) {
      map['frequenza'] = Variable<String>(
        $RicorrenzeTable.$converterfrequenza.toSql(frequenza.value),
      );
    }
    if (inizio.present) {
      map['inizio'] = Variable<String>(
        $RicorrenzeTable.$converterinizio.toSql(inizio.value),
      );
    }
    if (fine.present) {
      map['fine'] = Variable<String>(
        $RicorrenzeTable.$converterfinen.toSql(fine.value),
      );
    }
    if (generate.present) {
      map['generate'] = Variable<int>(generate.value);
    }
    if (automatica.present) {
      map['automatica'] = Variable<bool>(automatica.value);
    }
    if (meseSuccessivo.present) {
      map['mese_successivo'] = Variable<bool>(meseSuccessivo.value);
    }
    if (inPausa.present) {
      map['in_pausa'] = Variable<bool>(inPausa.value);
    }
    if (importoDaBanca.present) {
      map['importo_da_banca'] = Variable<bool>(importoDaBanca.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RicorrenzeCompanion(')
          ..write('id: $id, ')
          ..write('tipo: $tipo, ')
          ..write('importo: $importo, ')
          ..write('contoId: $contoId, ')
          ..write('versoContoId: $versoContoId, ')
          ..write('beneficiario: $beneficiario, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('nota: $nota, ')
          ..write('frequenza: $frequenza, ')
          ..write('inizio: $inizio, ')
          ..write('fine: $fine, ')
          ..write('generate: $generate, ')
          ..write('automatica: $automatica, ')
          ..write('meseSuccessivo: $meseSuccessivo, ')
          ..write('inPausa: $inPausa, ')
          ..write('importoDaBanca: $importoDaBanca, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ScadenzeInAttesaTable extends ScadenzeInAttesa
    with TableInfo<$ScadenzeInAttesaTable, ScadenzaInAttesa> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScadenzeInAttesaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ricorrenzaIdMeta = const VerificationMeta(
    'ricorrenzaId',
  );
  @override
  late final GeneratedColumn<String> ricorrenzaId = GeneratedColumn<String>(
    'ricorrenza_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES ricorrenze (id)',
    ),
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, String> data =
      GeneratedColumn<String>(
        'data',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($ScadenzeInAttesaTable.$converterdata);
  @override
  List<GeneratedColumn> get $columns => [id, ricorrenzaId, data];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'scadenze_in_attesa';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScadenzaInAttesa> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('ricorrenza_id')) {
      context.handle(
        _ricorrenzaIdMeta,
        ricorrenzaId.isAcceptableOrUnknown(
          data['ricorrenza_id']!,
          _ricorrenzaIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_ricorrenzaIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScadenzaInAttesa map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScadenzaInAttesa(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      ricorrenzaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ricorrenza_id'],
      )!,
      data: $ScadenzeInAttesaTable.$converterdata.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}data'],
        )!,
      ),
    );
  }

  @override
  $ScadenzeInAttesaTable createAlias(String alias) {
    return $ScadenzeInAttesaTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, String> $converterdata =
      const ConvertitoreGiorno();
}

class ScadenzaInAttesa extends DataClass
    implements Insertable<ScadenzaInAttesa> {
  final String id;
  final String ricorrenzaId;
  final DateTime data;
  const ScadenzaInAttesa({
    required this.id,
    required this.ricorrenzaId,
    required this.data,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['ricorrenza_id'] = Variable<String>(ricorrenzaId);
    {
      map['data'] = Variable<String>(
        $ScadenzeInAttesaTable.$converterdata.toSql(data),
      );
    }
    return map;
  }

  ScadenzeInAttesaCompanion toCompanion(bool nullToAbsent) {
    return ScadenzeInAttesaCompanion(
      id: Value(id),
      ricorrenzaId: Value(ricorrenzaId),
      data: Value(data),
    );
  }

  factory ScadenzaInAttesa.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScadenzaInAttesa(
      id: serializer.fromJson<String>(json['id']),
      ricorrenzaId: serializer.fromJson<String>(json['ricorrenzaId']),
      data: serializer.fromJson<DateTime>(json['data']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'ricorrenzaId': serializer.toJson<String>(ricorrenzaId),
      'data': serializer.toJson<DateTime>(data),
    };
  }

  ScadenzaInAttesa copyWith({
    String? id,
    String? ricorrenzaId,
    DateTime? data,
  }) => ScadenzaInAttesa(
    id: id ?? this.id,
    ricorrenzaId: ricorrenzaId ?? this.ricorrenzaId,
    data: data ?? this.data,
  );
  ScadenzaInAttesa copyWithCompanion(ScadenzeInAttesaCompanion data) {
    return ScadenzaInAttesa(
      id: data.id.present ? data.id.value : this.id,
      ricorrenzaId: data.ricorrenzaId.present
          ? data.ricorrenzaId.value
          : this.ricorrenzaId,
      data: data.data.present ? data.data.value : this.data,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScadenzaInAttesa(')
          ..write('id: $id, ')
          ..write('ricorrenzaId: $ricorrenzaId, ')
          ..write('data: $data')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, ricorrenzaId, data);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScadenzaInAttesa &&
          other.id == this.id &&
          other.ricorrenzaId == this.ricorrenzaId &&
          other.data == this.data);
}

class ScadenzeInAttesaCompanion extends UpdateCompanion<ScadenzaInAttesa> {
  final Value<String> id;
  final Value<String> ricorrenzaId;
  final Value<DateTime> data;
  final Value<int> rowid;
  const ScadenzeInAttesaCompanion({
    this.id = const Value.absent(),
    this.ricorrenzaId = const Value.absent(),
    this.data = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ScadenzeInAttesaCompanion.insert({
    required String id,
    required String ricorrenzaId,
    required DateTime data,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       ricorrenzaId = Value(ricorrenzaId),
       data = Value(data);
  static Insertable<ScadenzaInAttesa> custom({
    Expression<String>? id,
    Expression<String>? ricorrenzaId,
    Expression<String>? data,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (ricorrenzaId != null) 'ricorrenza_id': ricorrenzaId,
      if (data != null) 'data': data,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ScadenzeInAttesaCompanion copyWith({
    Value<String>? id,
    Value<String>? ricorrenzaId,
    Value<DateTime>? data,
    Value<int>? rowid,
  }) {
    return ScadenzeInAttesaCompanion(
      id: id ?? this.id,
      ricorrenzaId: ricorrenzaId ?? this.ricorrenzaId,
      data: data ?? this.data,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (ricorrenzaId.present) {
      map['ricorrenza_id'] = Variable<String>(ricorrenzaId.value);
    }
    if (data.present) {
      map['data'] = Variable<String>(
        $ScadenzeInAttesaTable.$converterdata.toSql(data.value),
      );
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScadenzeInAttesaCompanion(')
          ..write('id: $id, ')
          ..write('ricorrenzaId: $ricorrenzaId, ')
          ..write('data: $data, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CollegamentiBancaTable extends CollegamentiBanca
    with TableInfo<$CollegamentiBancaTable, CollegamentoBanca> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CollegamentiBancaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contoIdMeta = const VerificationMeta(
    'contoId',
  );
  @override
  late final GeneratedColumn<String> contoId = GeneratedColumn<String>(
    'conto_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES conti (id)',
    ),
  );
  static const VerificationMeta _bancaMeta = const VerificationMeta('banca');
  @override
  late final GeneratedColumn<String> banca = GeneratedColumn<String>(
    'banca',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _descrizioneMeta = const VerificationMeta(
    'descrizione',
  );
  @override
  late final GeneratedColumn<String> descrizione = GeneratedColumn<String>(
    'descrizione',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _scadenzaConsensoMeta = const VerificationMeta(
    'scadenzaConsenso',
  );
  @override
  late final GeneratedColumn<DateTime> scadenzaConsenso =
      GeneratedColumn<DateTime>(
        'scadenza_consenso',
        aliasedName,
        false,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _ultimoScaricoMeta = const VerificationMeta(
    'ultimoScarico',
  );
  @override
  late final GeneratedColumn<DateTime> ultimoScarico =
      GeneratedColumn<DateTime>(
        'ultimo_scarico',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime?, String> dataInizio =
      GeneratedColumn<String>(
        'data_inizio',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      ).withConverter<DateTime?>($CollegamentiBancaTable.$converterdataInizion);
  static const VerificationMeta _inizioSceltoMeta = const VerificationMeta(
    'inizioScelto',
  );
  @override
  late final GeneratedColumn<bool> inizioScelto = GeneratedColumn<bool>(
    'inizio_scelto',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("inizio_scelto" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _ordineMeta = const VerificationMeta('ordine');
  @override
  late final GeneratedColumn<int> ordine = GeneratedColumn<int>(
    'ordine',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _saldiMeta = const VerificationMeta('saldi');
  @override
  late final GeneratedColumn<String> saldi = GeneratedColumn<String>(
    'saldi',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _accantonatiMeta = const VerificationMeta(
    'accantonati',
  );
  @override
  late final GeneratedColumn<String> accantonati = GeneratedColumn<String>(
    'accantonati',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    contoId,
    banca,
    descrizione,
    scadenzaConsenso,
    ultimoScarico,
    dataInizio,
    inizioScelto,
    ordine,
    saldi,
    accantonati,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'collegamenti_banca';
  @override
  VerificationContext validateIntegrity(
    Insertable<CollegamentoBanca> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('conto_id')) {
      context.handle(
        _contoIdMeta,
        contoId.isAcceptableOrUnknown(data['conto_id']!, _contoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_contoIdMeta);
    }
    if (data.containsKey('banca')) {
      context.handle(
        _bancaMeta,
        banca.isAcceptableOrUnknown(data['banca']!, _bancaMeta),
      );
    } else if (isInserting) {
      context.missing(_bancaMeta);
    }
    if (data.containsKey('descrizione')) {
      context.handle(
        _descrizioneMeta,
        descrizione.isAcceptableOrUnknown(
          data['descrizione']!,
          _descrizioneMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_descrizioneMeta);
    }
    if (data.containsKey('scadenza_consenso')) {
      context.handle(
        _scadenzaConsensoMeta,
        scadenzaConsenso.isAcceptableOrUnknown(
          data['scadenza_consenso']!,
          _scadenzaConsensoMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_scadenzaConsensoMeta);
    }
    if (data.containsKey('ultimo_scarico')) {
      context.handle(
        _ultimoScaricoMeta,
        ultimoScarico.isAcceptableOrUnknown(
          data['ultimo_scarico']!,
          _ultimoScaricoMeta,
        ),
      );
    }
    if (data.containsKey('inizio_scelto')) {
      context.handle(
        _inizioSceltoMeta,
        inizioScelto.isAcceptableOrUnknown(
          data['inizio_scelto']!,
          _inizioSceltoMeta,
        ),
      );
    }
    if (data.containsKey('ordine')) {
      context.handle(
        _ordineMeta,
        ordine.isAcceptableOrUnknown(data['ordine']!, _ordineMeta),
      );
    }
    if (data.containsKey('saldi')) {
      context.handle(
        _saldiMeta,
        saldi.isAcceptableOrUnknown(data['saldi']!, _saldiMeta),
      );
    }
    if (data.containsKey('accantonati')) {
      context.handle(
        _accantonatiMeta,
        accantonati.isAcceptableOrUnknown(
          data['accantonati']!,
          _accantonatiMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CollegamentoBanca map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CollegamentoBanca(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      contoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conto_id'],
      )!,
      banca: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}banca'],
      )!,
      descrizione: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}descrizione'],
      )!,
      scadenzaConsenso: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}scadenza_consenso'],
      )!,
      ultimoScarico: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}ultimo_scarico'],
      ),
      dataInizio: $CollegamentiBancaTable.$converterdataInizion.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}data_inizio'],
        ),
      ),
      inizioScelto: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}inizio_scelto'],
      )!,
      ordine: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}ordine'],
      )!,
      saldi: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}saldi'],
      ),
      accantonati: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}accantonati'],
      ),
    );
  }

  @override
  $CollegamentiBancaTable createAlias(String alias) {
    return $CollegamentiBancaTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, String> $converterdataInizio =
      const ConvertitoreGiorno();
  static TypeConverter<DateTime?, String?> $converterdataInizion =
      NullAwareTypeConverter.wrap($converterdataInizio);
}

class CollegamentoBanca extends DataClass
    implements Insertable<CollegamentoBanca> {
  /// `identification_hash` del conto lato Enable Banking: resta uguale
  /// anche rinnovando il consenso, mentre l'`uid` cambia a ogni sessione e
  /// sta nel portachiavi.
  final String id;
  final String contoId;

  /// Nome della banca (ASPSP), per esempio "ING".
  final String banca;

  /// Nome o IBAN del conto bancario, per riconoscerlo.
  final String descrizione;
  final DateTime scadenzaConsenso;
  final DateTime? ultimoScarico;

  /// Data di partenza: i movimenti precedenti non si importano, perché il
  /// passato è già registrato a mano. `null` = tutto quello che la banca dà.
  final DateTime? dataInizio;

  /// Vero quando l'utente ha scelto la data di partenza ("Tutto" o una
  /// data); prima del primo scarico l'app la chiede.
  final bool inizioScelto;

  /// Posizione scelta a mano nell'elenco «Conti collegati» (si trascina);
  /// a parità, per descrizione.
  final int ordine;

  /// Ultimi saldi letti dalla banca (JSON di `SaldiBanca`, con data e ora
  /// dello scarico): viaggiano con il budget, così ogni dispositivo vede gli
  /// stessi. `null` = ancora nessuno.
  final String? saldi;

  /// Id dei conti dell'app che sulla banca stanno dentro questo conto
  /// (JSON, lista di testi): viaggia con il budget. `null` = mai scelto sul
  /// budget, si ripiega sul vecchio elenco del portachiavi.
  final String? accantonati;
  const CollegamentoBanca({
    required this.id,
    required this.contoId,
    required this.banca,
    required this.descrizione,
    required this.scadenzaConsenso,
    this.ultimoScarico,
    this.dataInizio,
    required this.inizioScelto,
    required this.ordine,
    this.saldi,
    this.accantonati,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['conto_id'] = Variable<String>(contoId);
    map['banca'] = Variable<String>(banca);
    map['descrizione'] = Variable<String>(descrizione);
    map['scadenza_consenso'] = Variable<DateTime>(scadenzaConsenso);
    if (!nullToAbsent || ultimoScarico != null) {
      map['ultimo_scarico'] = Variable<DateTime>(ultimoScarico);
    }
    if (!nullToAbsent || dataInizio != null) {
      map['data_inizio'] = Variable<String>(
        $CollegamentiBancaTable.$converterdataInizion.toSql(dataInizio),
      );
    }
    map['inizio_scelto'] = Variable<bool>(inizioScelto);
    map['ordine'] = Variable<int>(ordine);
    if (!nullToAbsent || saldi != null) {
      map['saldi'] = Variable<String>(saldi);
    }
    if (!nullToAbsent || accantonati != null) {
      map['accantonati'] = Variable<String>(accantonati);
    }
    return map;
  }

  CollegamentiBancaCompanion toCompanion(bool nullToAbsent) {
    return CollegamentiBancaCompanion(
      id: Value(id),
      contoId: Value(contoId),
      banca: Value(banca),
      descrizione: Value(descrizione),
      scadenzaConsenso: Value(scadenzaConsenso),
      ultimoScarico: ultimoScarico == null && nullToAbsent
          ? const Value.absent()
          : Value(ultimoScarico),
      dataInizio: dataInizio == null && nullToAbsent
          ? const Value.absent()
          : Value(dataInizio),
      inizioScelto: Value(inizioScelto),
      ordine: Value(ordine),
      saldi: saldi == null && nullToAbsent
          ? const Value.absent()
          : Value(saldi),
      accantonati: accantonati == null && nullToAbsent
          ? const Value.absent()
          : Value(accantonati),
    );
  }

  factory CollegamentoBanca.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CollegamentoBanca(
      id: serializer.fromJson<String>(json['id']),
      contoId: serializer.fromJson<String>(json['contoId']),
      banca: serializer.fromJson<String>(json['banca']),
      descrizione: serializer.fromJson<String>(json['descrizione']),
      scadenzaConsenso: serializer.fromJson<DateTime>(json['scadenzaConsenso']),
      ultimoScarico: serializer.fromJson<DateTime?>(json['ultimoScarico']),
      dataInizio: serializer.fromJson<DateTime?>(json['dataInizio']),
      inizioScelto: serializer.fromJson<bool>(json['inizioScelto']),
      ordine: serializer.fromJson<int>(json['ordine']),
      saldi: serializer.fromJson<String?>(json['saldi']),
      accantonati: serializer.fromJson<String?>(json['accantonati']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'contoId': serializer.toJson<String>(contoId),
      'banca': serializer.toJson<String>(banca),
      'descrizione': serializer.toJson<String>(descrizione),
      'scadenzaConsenso': serializer.toJson<DateTime>(scadenzaConsenso),
      'ultimoScarico': serializer.toJson<DateTime?>(ultimoScarico),
      'dataInizio': serializer.toJson<DateTime?>(dataInizio),
      'inizioScelto': serializer.toJson<bool>(inizioScelto),
      'ordine': serializer.toJson<int>(ordine),
      'saldi': serializer.toJson<String?>(saldi),
      'accantonati': serializer.toJson<String?>(accantonati),
    };
  }

  CollegamentoBanca copyWith({
    String? id,
    String? contoId,
    String? banca,
    String? descrizione,
    DateTime? scadenzaConsenso,
    Value<DateTime?> ultimoScarico = const Value.absent(),
    Value<DateTime?> dataInizio = const Value.absent(),
    bool? inizioScelto,
    int? ordine,
    Value<String?> saldi = const Value.absent(),
    Value<String?> accantonati = const Value.absent(),
  }) => CollegamentoBanca(
    id: id ?? this.id,
    contoId: contoId ?? this.contoId,
    banca: banca ?? this.banca,
    descrizione: descrizione ?? this.descrizione,
    scadenzaConsenso: scadenzaConsenso ?? this.scadenzaConsenso,
    ultimoScarico: ultimoScarico.present
        ? ultimoScarico.value
        : this.ultimoScarico,
    dataInizio: dataInizio.present ? dataInizio.value : this.dataInizio,
    inizioScelto: inizioScelto ?? this.inizioScelto,
    ordine: ordine ?? this.ordine,
    saldi: saldi.present ? saldi.value : this.saldi,
    accantonati: accantonati.present ? accantonati.value : this.accantonati,
  );
  CollegamentoBanca copyWithCompanion(CollegamentiBancaCompanion data) {
    return CollegamentoBanca(
      id: data.id.present ? data.id.value : this.id,
      contoId: data.contoId.present ? data.contoId.value : this.contoId,
      banca: data.banca.present ? data.banca.value : this.banca,
      descrizione: data.descrizione.present
          ? data.descrizione.value
          : this.descrizione,
      scadenzaConsenso: data.scadenzaConsenso.present
          ? data.scadenzaConsenso.value
          : this.scadenzaConsenso,
      ultimoScarico: data.ultimoScarico.present
          ? data.ultimoScarico.value
          : this.ultimoScarico,
      dataInizio: data.dataInizio.present
          ? data.dataInizio.value
          : this.dataInizio,
      inizioScelto: data.inizioScelto.present
          ? data.inizioScelto.value
          : this.inizioScelto,
      ordine: data.ordine.present ? data.ordine.value : this.ordine,
      saldi: data.saldi.present ? data.saldi.value : this.saldi,
      accantonati: data.accantonati.present
          ? data.accantonati.value
          : this.accantonati,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CollegamentoBanca(')
          ..write('id: $id, ')
          ..write('contoId: $contoId, ')
          ..write('banca: $banca, ')
          ..write('descrizione: $descrizione, ')
          ..write('scadenzaConsenso: $scadenzaConsenso, ')
          ..write('ultimoScarico: $ultimoScarico, ')
          ..write('dataInizio: $dataInizio, ')
          ..write('inizioScelto: $inizioScelto, ')
          ..write('ordine: $ordine, ')
          ..write('saldi: $saldi, ')
          ..write('accantonati: $accantonati')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    contoId,
    banca,
    descrizione,
    scadenzaConsenso,
    ultimoScarico,
    dataInizio,
    inizioScelto,
    ordine,
    saldi,
    accantonati,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CollegamentoBanca &&
          other.id == this.id &&
          other.contoId == this.contoId &&
          other.banca == this.banca &&
          other.descrizione == this.descrizione &&
          other.scadenzaConsenso == this.scadenzaConsenso &&
          other.ultimoScarico == this.ultimoScarico &&
          other.dataInizio == this.dataInizio &&
          other.inizioScelto == this.inizioScelto &&
          other.ordine == this.ordine &&
          other.saldi == this.saldi &&
          other.accantonati == this.accantonati);
}

class CollegamentiBancaCompanion extends UpdateCompanion<CollegamentoBanca> {
  final Value<String> id;
  final Value<String> contoId;
  final Value<String> banca;
  final Value<String> descrizione;
  final Value<DateTime> scadenzaConsenso;
  final Value<DateTime?> ultimoScarico;
  final Value<DateTime?> dataInizio;
  final Value<bool> inizioScelto;
  final Value<int> ordine;
  final Value<String?> saldi;
  final Value<String?> accantonati;
  final Value<int> rowid;
  const CollegamentiBancaCompanion({
    this.id = const Value.absent(),
    this.contoId = const Value.absent(),
    this.banca = const Value.absent(),
    this.descrizione = const Value.absent(),
    this.scadenzaConsenso = const Value.absent(),
    this.ultimoScarico = const Value.absent(),
    this.dataInizio = const Value.absent(),
    this.inizioScelto = const Value.absent(),
    this.ordine = const Value.absent(),
    this.saldi = const Value.absent(),
    this.accantonati = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CollegamentiBancaCompanion.insert({
    required String id,
    required String contoId,
    required String banca,
    required String descrizione,
    required DateTime scadenzaConsenso,
    this.ultimoScarico = const Value.absent(),
    this.dataInizio = const Value.absent(),
    this.inizioScelto = const Value.absent(),
    this.ordine = const Value.absent(),
    this.saldi = const Value.absent(),
    this.accantonati = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       contoId = Value(contoId),
       banca = Value(banca),
       descrizione = Value(descrizione),
       scadenzaConsenso = Value(scadenzaConsenso);
  static Insertable<CollegamentoBanca> custom({
    Expression<String>? id,
    Expression<String>? contoId,
    Expression<String>? banca,
    Expression<String>? descrizione,
    Expression<DateTime>? scadenzaConsenso,
    Expression<DateTime>? ultimoScarico,
    Expression<String>? dataInizio,
    Expression<bool>? inizioScelto,
    Expression<int>? ordine,
    Expression<String>? saldi,
    Expression<String>? accantonati,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (contoId != null) 'conto_id': contoId,
      if (banca != null) 'banca': banca,
      if (descrizione != null) 'descrizione': descrizione,
      if (scadenzaConsenso != null) 'scadenza_consenso': scadenzaConsenso,
      if (ultimoScarico != null) 'ultimo_scarico': ultimoScarico,
      if (dataInizio != null) 'data_inizio': dataInizio,
      if (inizioScelto != null) 'inizio_scelto': inizioScelto,
      if (ordine != null) 'ordine': ordine,
      if (saldi != null) 'saldi': saldi,
      if (accantonati != null) 'accantonati': accantonati,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CollegamentiBancaCompanion copyWith({
    Value<String>? id,
    Value<String>? contoId,
    Value<String>? banca,
    Value<String>? descrizione,
    Value<DateTime>? scadenzaConsenso,
    Value<DateTime?>? ultimoScarico,
    Value<DateTime?>? dataInizio,
    Value<bool>? inizioScelto,
    Value<int>? ordine,
    Value<String?>? saldi,
    Value<String?>? accantonati,
    Value<int>? rowid,
  }) {
    return CollegamentiBancaCompanion(
      id: id ?? this.id,
      contoId: contoId ?? this.contoId,
      banca: banca ?? this.banca,
      descrizione: descrizione ?? this.descrizione,
      scadenzaConsenso: scadenzaConsenso ?? this.scadenzaConsenso,
      ultimoScarico: ultimoScarico ?? this.ultimoScarico,
      dataInizio: dataInizio ?? this.dataInizio,
      inizioScelto: inizioScelto ?? this.inizioScelto,
      ordine: ordine ?? this.ordine,
      saldi: saldi ?? this.saldi,
      accantonati: accantonati ?? this.accantonati,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (contoId.present) {
      map['conto_id'] = Variable<String>(contoId.value);
    }
    if (banca.present) {
      map['banca'] = Variable<String>(banca.value);
    }
    if (descrizione.present) {
      map['descrizione'] = Variable<String>(descrizione.value);
    }
    if (scadenzaConsenso.present) {
      map['scadenza_consenso'] = Variable<DateTime>(scadenzaConsenso.value);
    }
    if (ultimoScarico.present) {
      map['ultimo_scarico'] = Variable<DateTime>(ultimoScarico.value);
    }
    if (dataInizio.present) {
      map['data_inizio'] = Variable<String>(
        $CollegamentiBancaTable.$converterdataInizion.toSql(dataInizio.value),
      );
    }
    if (inizioScelto.present) {
      map['inizio_scelto'] = Variable<bool>(inizioScelto.value);
    }
    if (ordine.present) {
      map['ordine'] = Variable<int>(ordine.value);
    }
    if (saldi.present) {
      map['saldi'] = Variable<String>(saldi.value);
    }
    if (accantonati.present) {
      map['accantonati'] = Variable<String>(accantonati.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CollegamentiBancaCompanion(')
          ..write('id: $id, ')
          ..write('contoId: $contoId, ')
          ..write('banca: $banca, ')
          ..write('descrizione: $descrizione, ')
          ..write('scadenzaConsenso: $scadenzaConsenso, ')
          ..write('ultimoScarico: $ultimoScarico, ')
          ..write('dataInizio: $dataInizio, ')
          ..write('inizioScelto: $inizioScelto, ')
          ..write('ordine: $ordine, ')
          ..write('saldi: $saldi, ')
          ..write('accantonati: $accantonati, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RegoleBeneficiarioTable extends RegoleBeneficiario
    with TableInfo<$RegoleBeneficiarioTable, RegolaCategoria> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RegoleBeneficiarioTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _testoMeta = const VerificationMeta('testo');
  @override
  late final GeneratedColumn<String> testo = GeneratedColumn<String>(
    'testo',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _categoriaIdMeta = const VerificationMeta(
    'categoriaId',
  );
  @override
  late final GeneratedColumn<String> categoriaId = GeneratedColumn<String>(
    'categoria_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES categorie (id)',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [id, testo, categoriaId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'regole_beneficiario';
  @override
  VerificationContext validateIntegrity(
    Insertable<RegolaCategoria> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('testo')) {
      context.handle(
        _testoMeta,
        testo.isAcceptableOrUnknown(data['testo']!, _testoMeta),
      );
    } else if (isInserting) {
      context.missing(_testoMeta);
    }
    if (data.containsKey('categoria_id')) {
      context.handle(
        _categoriaIdMeta,
        categoriaId.isAcceptableOrUnknown(
          data['categoria_id']!,
          _categoriaIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_categoriaIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  RegolaCategoria map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RegolaCategoria(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      testo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}testo'],
      )!,
      categoriaId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}categoria_id'],
      )!,
    );
  }

  @override
  $RegoleBeneficiarioTable createAlias(String alias) {
    return $RegoleBeneficiarioTable(attachedDatabase, alias);
  }
}

class RegolaCategoria extends DataClass implements Insertable<RegolaCategoria> {
  final String id;
  final String testo;
  final String categoriaId;
  const RegolaCategoria({
    required this.id,
    required this.testo,
    required this.categoriaId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['testo'] = Variable<String>(testo);
    map['categoria_id'] = Variable<String>(categoriaId);
    return map;
  }

  RegoleBeneficiarioCompanion toCompanion(bool nullToAbsent) {
    return RegoleBeneficiarioCompanion(
      id: Value(id),
      testo: Value(testo),
      categoriaId: Value(categoriaId),
    );
  }

  factory RegolaCategoria.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RegolaCategoria(
      id: serializer.fromJson<String>(json['id']),
      testo: serializer.fromJson<String>(json['testo']),
      categoriaId: serializer.fromJson<String>(json['categoriaId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'testo': serializer.toJson<String>(testo),
      'categoriaId': serializer.toJson<String>(categoriaId),
    };
  }

  RegolaCategoria copyWith({String? id, String? testo, String? categoriaId}) =>
      RegolaCategoria(
        id: id ?? this.id,
        testo: testo ?? this.testo,
        categoriaId: categoriaId ?? this.categoriaId,
      );
  RegolaCategoria copyWithCompanion(RegoleBeneficiarioCompanion data) {
    return RegolaCategoria(
      id: data.id.present ? data.id.value : this.id,
      testo: data.testo.present ? data.testo.value : this.testo,
      categoriaId: data.categoriaId.present
          ? data.categoriaId.value
          : this.categoriaId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RegolaCategoria(')
          ..write('id: $id, ')
          ..write('testo: $testo, ')
          ..write('categoriaId: $categoriaId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, testo, categoriaId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RegolaCategoria &&
          other.id == this.id &&
          other.testo == this.testo &&
          other.categoriaId == this.categoriaId);
}

class RegoleBeneficiarioCompanion extends UpdateCompanion<RegolaCategoria> {
  final Value<String> id;
  final Value<String> testo;
  final Value<String> categoriaId;
  final Value<int> rowid;
  const RegoleBeneficiarioCompanion({
    this.id = const Value.absent(),
    this.testo = const Value.absent(),
    this.categoriaId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RegoleBeneficiarioCompanion.insert({
    required String id,
    required String testo,
    required String categoriaId,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       testo = Value(testo),
       categoriaId = Value(categoriaId);
  static Insertable<RegolaCategoria> custom({
    Expression<String>? id,
    Expression<String>? testo,
    Expression<String>? categoriaId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (testo != null) 'testo': testo,
      if (categoriaId != null) 'categoria_id': categoriaId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RegoleBeneficiarioCompanion copyWith({
    Value<String>? id,
    Value<String>? testo,
    Value<String>? categoriaId,
    Value<int>? rowid,
  }) {
    return RegoleBeneficiarioCompanion(
      id: id ?? this.id,
      testo: testo ?? this.testo,
      categoriaId: categoriaId ?? this.categoriaId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (testo.present) {
      map['testo'] = Variable<String>(testo.value);
    }
    if (categoriaId.present) {
      map['categoria_id'] = Variable<String>(categoriaId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RegoleBeneficiarioCompanion(')
          ..write('id: $id, ')
          ..write('testo: $testo, ')
          ..write('categoriaId: $categoriaId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MovimentiDaAbbinareTable extends MovimentiDaAbbinare
    with TableInfo<$MovimentiDaAbbinareTable, MovimentoDaAbbinare> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MovimentiDaAbbinareTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contoIdMeta = const VerificationMeta(
    'contoId',
  );
  @override
  late final GeneratedColumn<String> contoId = GeneratedColumn<String>(
    'conto_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES conti (id)',
    ),
  );
  static const VerificationMeta _idEsternoMeta = const VerificationMeta(
    'idEsterno',
  );
  @override
  late final GeneratedColumn<String> idEsterno = GeneratedColumn<String>(
    'id_esterno',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, String> data =
      GeneratedColumn<String>(
        'data',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($MovimentiDaAbbinareTable.$converterdata);
  static const VerificationMeta _importoMeta = const VerificationMeta(
    'importo',
  );
  @override
  late final GeneratedColumn<int> importo = GeneratedColumn<int>(
    'importo',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _beneficiarioMeta = const VerificationMeta(
    'beneficiario',
  );
  @override
  late final GeneratedColumn<String> beneficiario = GeneratedColumn<String>(
    'beneficiario',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _causaleMeta = const VerificationMeta(
    'causale',
  );
  @override
  late final GeneratedColumn<String> causale = GeneratedColumn<String>(
    'causale',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _candidatiMeta = const VerificationMeta(
    'candidati',
  );
  @override
  late final GeneratedColumn<String> candidati = GeneratedColumn<String>(
    'candidati',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    contoId,
    idEsterno,
    data,
    importo,
    beneficiario,
    causale,
    candidati,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'movimenti_da_abbinare';
  @override
  VerificationContext validateIntegrity(
    Insertable<MovimentoDaAbbinare> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('conto_id')) {
      context.handle(
        _contoIdMeta,
        contoId.isAcceptableOrUnknown(data['conto_id']!, _contoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_contoIdMeta);
    }
    if (data.containsKey('id_esterno')) {
      context.handle(
        _idEsternoMeta,
        idEsterno.isAcceptableOrUnknown(data['id_esterno']!, _idEsternoMeta),
      );
    } else if (isInserting) {
      context.missing(_idEsternoMeta);
    }
    if (data.containsKey('importo')) {
      context.handle(
        _importoMeta,
        importo.isAcceptableOrUnknown(data['importo']!, _importoMeta),
      );
    } else if (isInserting) {
      context.missing(_importoMeta);
    }
    if (data.containsKey('beneficiario')) {
      context.handle(
        _beneficiarioMeta,
        beneficiario.isAcceptableOrUnknown(
          data['beneficiario']!,
          _beneficiarioMeta,
        ),
      );
    }
    if (data.containsKey('causale')) {
      context.handle(
        _causaleMeta,
        causale.isAcceptableOrUnknown(data['causale']!, _causaleMeta),
      );
    }
    if (data.containsKey('candidati')) {
      context.handle(
        _candidatiMeta,
        candidati.isAcceptableOrUnknown(data['candidati']!, _candidatiMeta),
      );
    } else if (isInserting) {
      context.missing(_candidatiMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MovimentoDaAbbinare map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MovimentoDaAbbinare(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      contoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conto_id'],
      )!,
      idEsterno: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id_esterno'],
      )!,
      data: $MovimentiDaAbbinareTable.$converterdata.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}data'],
        )!,
      ),
      importo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}importo'],
      )!,
      beneficiario: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}beneficiario'],
      ),
      causale: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}causale'],
      ),
      candidati: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}candidati'],
      )!,
    );
  }

  @override
  $MovimentiDaAbbinareTable createAlias(String alias) {
    return $MovimentiDaAbbinareTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, String> $converterdata =
      const ConvertitoreGiorno();
}

class MovimentoDaAbbinare extends DataClass
    implements Insertable<MovimentoDaAbbinare> {
  final String id;
  final String contoId;

  /// Id del movimento della banca, come [Transazioni.idEsterno].
  final String idEsterno;
  final DateTime data;

  /// Centesimi: negativi per le uscite, positivi per le entrate.
  final int importo;
  final String? beneficiario;
  final String? causale;

  /// Id delle transazioni candidate, separati da virgole, dalla più vicina.
  final String candidati;
  const MovimentoDaAbbinare({
    required this.id,
    required this.contoId,
    required this.idEsterno,
    required this.data,
    required this.importo,
    this.beneficiario,
    this.causale,
    required this.candidati,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['conto_id'] = Variable<String>(contoId);
    map['id_esterno'] = Variable<String>(idEsterno);
    {
      map['data'] = Variable<String>(
        $MovimentiDaAbbinareTable.$converterdata.toSql(data),
      );
    }
    map['importo'] = Variable<int>(importo);
    if (!nullToAbsent || beneficiario != null) {
      map['beneficiario'] = Variable<String>(beneficiario);
    }
    if (!nullToAbsent || causale != null) {
      map['causale'] = Variable<String>(causale);
    }
    map['candidati'] = Variable<String>(candidati);
    return map;
  }

  MovimentiDaAbbinareCompanion toCompanion(bool nullToAbsent) {
    return MovimentiDaAbbinareCompanion(
      id: Value(id),
      contoId: Value(contoId),
      idEsterno: Value(idEsterno),
      data: Value(data),
      importo: Value(importo),
      beneficiario: beneficiario == null && nullToAbsent
          ? const Value.absent()
          : Value(beneficiario),
      causale: causale == null && nullToAbsent
          ? const Value.absent()
          : Value(causale),
      candidati: Value(candidati),
    );
  }

  factory MovimentoDaAbbinare.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MovimentoDaAbbinare(
      id: serializer.fromJson<String>(json['id']),
      contoId: serializer.fromJson<String>(json['contoId']),
      idEsterno: serializer.fromJson<String>(json['idEsterno']),
      data: serializer.fromJson<DateTime>(json['data']),
      importo: serializer.fromJson<int>(json['importo']),
      beneficiario: serializer.fromJson<String?>(json['beneficiario']),
      causale: serializer.fromJson<String?>(json['causale']),
      candidati: serializer.fromJson<String>(json['candidati']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'contoId': serializer.toJson<String>(contoId),
      'idEsterno': serializer.toJson<String>(idEsterno),
      'data': serializer.toJson<DateTime>(data),
      'importo': serializer.toJson<int>(importo),
      'beneficiario': serializer.toJson<String?>(beneficiario),
      'causale': serializer.toJson<String?>(causale),
      'candidati': serializer.toJson<String>(candidati),
    };
  }

  MovimentoDaAbbinare copyWith({
    String? id,
    String? contoId,
    String? idEsterno,
    DateTime? data,
    int? importo,
    Value<String?> beneficiario = const Value.absent(),
    Value<String?> causale = const Value.absent(),
    String? candidati,
  }) => MovimentoDaAbbinare(
    id: id ?? this.id,
    contoId: contoId ?? this.contoId,
    idEsterno: idEsterno ?? this.idEsterno,
    data: data ?? this.data,
    importo: importo ?? this.importo,
    beneficiario: beneficiario.present ? beneficiario.value : this.beneficiario,
    causale: causale.present ? causale.value : this.causale,
    candidati: candidati ?? this.candidati,
  );
  MovimentoDaAbbinare copyWithCompanion(MovimentiDaAbbinareCompanion data) {
    return MovimentoDaAbbinare(
      id: data.id.present ? data.id.value : this.id,
      contoId: data.contoId.present ? data.contoId.value : this.contoId,
      idEsterno: data.idEsterno.present ? data.idEsterno.value : this.idEsterno,
      data: data.data.present ? data.data.value : this.data,
      importo: data.importo.present ? data.importo.value : this.importo,
      beneficiario: data.beneficiario.present
          ? data.beneficiario.value
          : this.beneficiario,
      causale: data.causale.present ? data.causale.value : this.causale,
      candidati: data.candidati.present ? data.candidati.value : this.candidati,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MovimentoDaAbbinare(')
          ..write('id: $id, ')
          ..write('contoId: $contoId, ')
          ..write('idEsterno: $idEsterno, ')
          ..write('data: $data, ')
          ..write('importo: $importo, ')
          ..write('beneficiario: $beneficiario, ')
          ..write('causale: $causale, ')
          ..write('candidati: $candidati')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    contoId,
    idEsterno,
    data,
    importo,
    beneficiario,
    causale,
    candidati,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MovimentoDaAbbinare &&
          other.id == this.id &&
          other.contoId == this.contoId &&
          other.idEsterno == this.idEsterno &&
          other.data == this.data &&
          other.importo == this.importo &&
          other.beneficiario == this.beneficiario &&
          other.causale == this.causale &&
          other.candidati == this.candidati);
}

class MovimentiDaAbbinareCompanion
    extends UpdateCompanion<MovimentoDaAbbinare> {
  final Value<String> id;
  final Value<String> contoId;
  final Value<String> idEsterno;
  final Value<DateTime> data;
  final Value<int> importo;
  final Value<String?> beneficiario;
  final Value<String?> causale;
  final Value<String> candidati;
  final Value<int> rowid;
  const MovimentiDaAbbinareCompanion({
    this.id = const Value.absent(),
    this.contoId = const Value.absent(),
    this.idEsterno = const Value.absent(),
    this.data = const Value.absent(),
    this.importo = const Value.absent(),
    this.beneficiario = const Value.absent(),
    this.causale = const Value.absent(),
    this.candidati = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MovimentiDaAbbinareCompanion.insert({
    required String id,
    required String contoId,
    required String idEsterno,
    required DateTime data,
    required int importo,
    this.beneficiario = const Value.absent(),
    this.causale = const Value.absent(),
    required String candidati,
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       contoId = Value(contoId),
       idEsterno = Value(idEsterno),
       data = Value(data),
       importo = Value(importo),
       candidati = Value(candidati);
  static Insertable<MovimentoDaAbbinare> custom({
    Expression<String>? id,
    Expression<String>? contoId,
    Expression<String>? idEsterno,
    Expression<String>? data,
    Expression<int>? importo,
    Expression<String>? beneficiario,
    Expression<String>? causale,
    Expression<String>? candidati,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (contoId != null) 'conto_id': contoId,
      if (idEsterno != null) 'id_esterno': idEsterno,
      if (data != null) 'data': data,
      if (importo != null) 'importo': importo,
      if (beneficiario != null) 'beneficiario': beneficiario,
      if (causale != null) 'causale': causale,
      if (candidati != null) 'candidati': candidati,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MovimentiDaAbbinareCompanion copyWith({
    Value<String>? id,
    Value<String>? contoId,
    Value<String>? idEsterno,
    Value<DateTime>? data,
    Value<int>? importo,
    Value<String?>? beneficiario,
    Value<String?>? causale,
    Value<String>? candidati,
    Value<int>? rowid,
  }) {
    return MovimentiDaAbbinareCompanion(
      id: id ?? this.id,
      contoId: contoId ?? this.contoId,
      idEsterno: idEsterno ?? this.idEsterno,
      data: data ?? this.data,
      importo: importo ?? this.importo,
      beneficiario: beneficiario ?? this.beneficiario,
      causale: causale ?? this.causale,
      candidati: candidati ?? this.candidati,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (contoId.present) {
      map['conto_id'] = Variable<String>(contoId.value);
    }
    if (idEsterno.present) {
      map['id_esterno'] = Variable<String>(idEsterno.value);
    }
    if (data.present) {
      map['data'] = Variable<String>(
        $MovimentiDaAbbinareTable.$converterdata.toSql(data.value),
      );
    }
    if (importo.present) {
      map['importo'] = Variable<int>(importo.value);
    }
    if (beneficiario.present) {
      map['beneficiario'] = Variable<String>(beneficiario.value);
    }
    if (causale.present) {
      map['causale'] = Variable<String>(causale.value);
    }
    if (candidati.present) {
      map['candidati'] = Variable<String>(candidati.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MovimentiDaAbbinareCompanion(')
          ..write('id: $id, ')
          ..write('contoId: $contoId, ')
          ..write('idEsterno: $idEsterno, ')
          ..write('data: $data, ')
          ..write('importo: $importo, ')
          ..write('beneficiario: $beneficiario, ')
          ..write('causale: $causale, ')
          ..write('candidati: $candidati, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $StoricoBancaTable extends StoricoBanca
    with TableInfo<$StoricoBancaTable, MovimentoStorico> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $StoricoBancaTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contoIdMeta = const VerificationMeta(
    'contoId',
  );
  @override
  late final GeneratedColumn<String> contoId = GeneratedColumn<String>(
    'conto_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idEsternoMeta = const VerificationMeta(
    'idEsterno',
  );
  @override
  late final GeneratedColumn<String> idEsterno = GeneratedColumn<String>(
    'id_esterno',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bancaMeta = const VerificationMeta('banca');
  @override
  late final GeneratedColumn<String> banca = GeneratedColumn<String>(
    'banca',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<DateTime, String> data =
      GeneratedColumn<String>(
        'data',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<DateTime>($StoricoBancaTable.$converterdata);
  static const VerificationMeta _importoMeta = const VerificationMeta(
    'importo',
  );
  @override
  late final GeneratedColumn<int> importo = GeneratedColumn<int>(
    'importo',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _beneficiarioMeta = const VerificationMeta(
    'beneficiario',
  );
  @override
  late final GeneratedColumn<String> beneficiario = GeneratedColumn<String>(
    'beneficiario',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _causaleMeta = const VerificationMeta(
    'causale',
  );
  @override
  late final GeneratedColumn<String> causale = GeneratedColumn<String>(
    'causale',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  late final GeneratedColumnWithTypeConverter<EsitoBanca, String> esito =
      GeneratedColumn<String>(
        'esito',
        aliasedName,
        false,
        type: DriftSqlType.string,
        requiredDuringInsert: true,
      ).withConverter<EsitoBanca>($StoricoBancaTable.$converteresito);
  static const VerificationMeta _transazioneIdMeta = const VerificationMeta(
    'transazioneId',
  );
  @override
  late final GeneratedColumn<String> transazioneId = GeneratedColumn<String>(
    'transazione_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _scaricatoIlMeta = const VerificationMeta(
    'scaricatoIl',
  );
  @override
  late final GeneratedColumn<DateTime> scaricatoIl = GeneratedColumn<DateTime>(
    'scaricato_il',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    contoId,
    idEsterno,
    banca,
    data,
    importo,
    beneficiario,
    causale,
    esito,
    transazioneId,
    scaricatoIl,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'storico_banca';
  @override
  VerificationContext validateIntegrity(
    Insertable<MovimentoStorico> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('conto_id')) {
      context.handle(
        _contoIdMeta,
        contoId.isAcceptableOrUnknown(data['conto_id']!, _contoIdMeta),
      );
    } else if (isInserting) {
      context.missing(_contoIdMeta);
    }
    if (data.containsKey('id_esterno')) {
      context.handle(
        _idEsternoMeta,
        idEsterno.isAcceptableOrUnknown(data['id_esterno']!, _idEsternoMeta),
      );
    } else if (isInserting) {
      context.missing(_idEsternoMeta);
    }
    if (data.containsKey('banca')) {
      context.handle(
        _bancaMeta,
        banca.isAcceptableOrUnknown(data['banca']!, _bancaMeta),
      );
    }
    if (data.containsKey('importo')) {
      context.handle(
        _importoMeta,
        importo.isAcceptableOrUnknown(data['importo']!, _importoMeta),
      );
    } else if (isInserting) {
      context.missing(_importoMeta);
    }
    if (data.containsKey('beneficiario')) {
      context.handle(
        _beneficiarioMeta,
        beneficiario.isAcceptableOrUnknown(
          data['beneficiario']!,
          _beneficiarioMeta,
        ),
      );
    }
    if (data.containsKey('causale')) {
      context.handle(
        _causaleMeta,
        causale.isAcceptableOrUnknown(data['causale']!, _causaleMeta),
      );
    }
    if (data.containsKey('transazione_id')) {
      context.handle(
        _transazioneIdMeta,
        transazioneId.isAcceptableOrUnknown(
          data['transazione_id']!,
          _transazioneIdMeta,
        ),
      );
    }
    if (data.containsKey('scaricato_il')) {
      context.handle(
        _scaricatoIlMeta,
        scaricatoIl.isAcceptableOrUnknown(
          data['scaricato_il']!,
          _scaricatoIlMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MovimentoStorico map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MovimentoStorico(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      contoId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}conto_id'],
      )!,
      idEsterno: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id_esterno'],
      )!,
      banca: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}banca'],
      ),
      data: $StoricoBancaTable.$converterdata.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}data'],
        )!,
      ),
      importo: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}importo'],
      )!,
      beneficiario: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}beneficiario'],
      ),
      causale: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}causale'],
      ),
      esito: $StoricoBancaTable.$converteresito.fromSql(
        attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}esito'],
        )!,
      ),
      transazioneId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}transazione_id'],
      ),
      scaricatoIl: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}scaricato_il'],
      ),
    );
  }

  @override
  $StoricoBancaTable createAlias(String alias) {
    return $StoricoBancaTable(attachedDatabase, alias);
  }

  static TypeConverter<DateTime, String> $converterdata =
      const ConvertitoreGiorno();
  static JsonTypeConverter2<EsitoBanca, String, String> $converteresito =
      const EnumNameConverter<EsitoBanca>(EsitoBanca.values);
}

class MovimentoStorico extends DataClass
    implements Insertable<MovimentoStorico> {
  final String id;

  /// Conto dell'app; senza vincolo, così lo storico non blocca nulla.
  final String contoId;
  final String idEsterno;

  /// Banca del collegamento al momento dello scarico (ING, Webank…).
  final String? banca;
  final DateTime data;

  /// Centesimi: negativi per le uscite, positivi per le entrate.
  final int importo;
  final String? beneficiario;
  final String? causale;
  final EsitoBanca esito;

  /// Transazione legata; può non esistere più se è stata eliminata.
  final String? transazioneId;

  /// Quando è stato scaricato; `null` per le righe ricostruite.
  final DateTime? scaricatoIl;
  const MovimentoStorico({
    required this.id,
    required this.contoId,
    required this.idEsterno,
    this.banca,
    required this.data,
    required this.importo,
    this.beneficiario,
    this.causale,
    required this.esito,
    this.transazioneId,
    this.scaricatoIl,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['conto_id'] = Variable<String>(contoId);
    map['id_esterno'] = Variable<String>(idEsterno);
    if (!nullToAbsent || banca != null) {
      map['banca'] = Variable<String>(banca);
    }
    {
      map['data'] = Variable<String>(
        $StoricoBancaTable.$converterdata.toSql(data),
      );
    }
    map['importo'] = Variable<int>(importo);
    if (!nullToAbsent || beneficiario != null) {
      map['beneficiario'] = Variable<String>(beneficiario);
    }
    if (!nullToAbsent || causale != null) {
      map['causale'] = Variable<String>(causale);
    }
    {
      map['esito'] = Variable<String>(
        $StoricoBancaTable.$converteresito.toSql(esito),
      );
    }
    if (!nullToAbsent || transazioneId != null) {
      map['transazione_id'] = Variable<String>(transazioneId);
    }
    if (!nullToAbsent || scaricatoIl != null) {
      map['scaricato_il'] = Variable<DateTime>(scaricatoIl);
    }
    return map;
  }

  StoricoBancaCompanion toCompanion(bool nullToAbsent) {
    return StoricoBancaCompanion(
      id: Value(id),
      contoId: Value(contoId),
      idEsterno: Value(idEsterno),
      banca: banca == null && nullToAbsent
          ? const Value.absent()
          : Value(banca),
      data: Value(data),
      importo: Value(importo),
      beneficiario: beneficiario == null && nullToAbsent
          ? const Value.absent()
          : Value(beneficiario),
      causale: causale == null && nullToAbsent
          ? const Value.absent()
          : Value(causale),
      esito: Value(esito),
      transazioneId: transazioneId == null && nullToAbsent
          ? const Value.absent()
          : Value(transazioneId),
      scaricatoIl: scaricatoIl == null && nullToAbsent
          ? const Value.absent()
          : Value(scaricatoIl),
    );
  }

  factory MovimentoStorico.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MovimentoStorico(
      id: serializer.fromJson<String>(json['id']),
      contoId: serializer.fromJson<String>(json['contoId']),
      idEsterno: serializer.fromJson<String>(json['idEsterno']),
      banca: serializer.fromJson<String?>(json['banca']),
      data: serializer.fromJson<DateTime>(json['data']),
      importo: serializer.fromJson<int>(json['importo']),
      beneficiario: serializer.fromJson<String?>(json['beneficiario']),
      causale: serializer.fromJson<String?>(json['causale']),
      esito: $StoricoBancaTable.$converteresito.fromJson(
        serializer.fromJson<String>(json['esito']),
      ),
      transazioneId: serializer.fromJson<String?>(json['transazioneId']),
      scaricatoIl: serializer.fromJson<DateTime?>(json['scaricatoIl']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'contoId': serializer.toJson<String>(contoId),
      'idEsterno': serializer.toJson<String>(idEsterno),
      'banca': serializer.toJson<String?>(banca),
      'data': serializer.toJson<DateTime>(data),
      'importo': serializer.toJson<int>(importo),
      'beneficiario': serializer.toJson<String?>(beneficiario),
      'causale': serializer.toJson<String?>(causale),
      'esito': serializer.toJson<String>(
        $StoricoBancaTable.$converteresito.toJson(esito),
      ),
      'transazioneId': serializer.toJson<String?>(transazioneId),
      'scaricatoIl': serializer.toJson<DateTime?>(scaricatoIl),
    };
  }

  MovimentoStorico copyWith({
    String? id,
    String? contoId,
    String? idEsterno,
    Value<String?> banca = const Value.absent(),
    DateTime? data,
    int? importo,
    Value<String?> beneficiario = const Value.absent(),
    Value<String?> causale = const Value.absent(),
    EsitoBanca? esito,
    Value<String?> transazioneId = const Value.absent(),
    Value<DateTime?> scaricatoIl = const Value.absent(),
  }) => MovimentoStorico(
    id: id ?? this.id,
    contoId: contoId ?? this.contoId,
    idEsterno: idEsterno ?? this.idEsterno,
    banca: banca.present ? banca.value : this.banca,
    data: data ?? this.data,
    importo: importo ?? this.importo,
    beneficiario: beneficiario.present ? beneficiario.value : this.beneficiario,
    causale: causale.present ? causale.value : this.causale,
    esito: esito ?? this.esito,
    transazioneId: transazioneId.present
        ? transazioneId.value
        : this.transazioneId,
    scaricatoIl: scaricatoIl.present ? scaricatoIl.value : this.scaricatoIl,
  );
  MovimentoStorico copyWithCompanion(StoricoBancaCompanion data) {
    return MovimentoStorico(
      id: data.id.present ? data.id.value : this.id,
      contoId: data.contoId.present ? data.contoId.value : this.contoId,
      idEsterno: data.idEsterno.present ? data.idEsterno.value : this.idEsterno,
      banca: data.banca.present ? data.banca.value : this.banca,
      data: data.data.present ? data.data.value : this.data,
      importo: data.importo.present ? data.importo.value : this.importo,
      beneficiario: data.beneficiario.present
          ? data.beneficiario.value
          : this.beneficiario,
      causale: data.causale.present ? data.causale.value : this.causale,
      esito: data.esito.present ? data.esito.value : this.esito,
      transazioneId: data.transazioneId.present
          ? data.transazioneId.value
          : this.transazioneId,
      scaricatoIl: data.scaricatoIl.present
          ? data.scaricatoIl.value
          : this.scaricatoIl,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MovimentoStorico(')
          ..write('id: $id, ')
          ..write('contoId: $contoId, ')
          ..write('idEsterno: $idEsterno, ')
          ..write('banca: $banca, ')
          ..write('data: $data, ')
          ..write('importo: $importo, ')
          ..write('beneficiario: $beneficiario, ')
          ..write('causale: $causale, ')
          ..write('esito: $esito, ')
          ..write('transazioneId: $transazioneId, ')
          ..write('scaricatoIl: $scaricatoIl')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    contoId,
    idEsterno,
    banca,
    data,
    importo,
    beneficiario,
    causale,
    esito,
    transazioneId,
    scaricatoIl,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MovimentoStorico &&
          other.id == this.id &&
          other.contoId == this.contoId &&
          other.idEsterno == this.idEsterno &&
          other.banca == this.banca &&
          other.data == this.data &&
          other.importo == this.importo &&
          other.beneficiario == this.beneficiario &&
          other.causale == this.causale &&
          other.esito == this.esito &&
          other.transazioneId == this.transazioneId &&
          other.scaricatoIl == this.scaricatoIl);
}

class StoricoBancaCompanion extends UpdateCompanion<MovimentoStorico> {
  final Value<String> id;
  final Value<String> contoId;
  final Value<String> idEsterno;
  final Value<String?> banca;
  final Value<DateTime> data;
  final Value<int> importo;
  final Value<String?> beneficiario;
  final Value<String?> causale;
  final Value<EsitoBanca> esito;
  final Value<String?> transazioneId;
  final Value<DateTime?> scaricatoIl;
  final Value<int> rowid;
  const StoricoBancaCompanion({
    this.id = const Value.absent(),
    this.contoId = const Value.absent(),
    this.idEsterno = const Value.absent(),
    this.banca = const Value.absent(),
    this.data = const Value.absent(),
    this.importo = const Value.absent(),
    this.beneficiario = const Value.absent(),
    this.causale = const Value.absent(),
    this.esito = const Value.absent(),
    this.transazioneId = const Value.absent(),
    this.scaricatoIl = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  StoricoBancaCompanion.insert({
    required String id,
    required String contoId,
    required String idEsterno,
    this.banca = const Value.absent(),
    required DateTime data,
    required int importo,
    this.beneficiario = const Value.absent(),
    this.causale = const Value.absent(),
    required EsitoBanca esito,
    this.transazioneId = const Value.absent(),
    this.scaricatoIl = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       contoId = Value(contoId),
       idEsterno = Value(idEsterno),
       data = Value(data),
       importo = Value(importo),
       esito = Value(esito);
  static Insertable<MovimentoStorico> custom({
    Expression<String>? id,
    Expression<String>? contoId,
    Expression<String>? idEsterno,
    Expression<String>? banca,
    Expression<String>? data,
    Expression<int>? importo,
    Expression<String>? beneficiario,
    Expression<String>? causale,
    Expression<String>? esito,
    Expression<String>? transazioneId,
    Expression<DateTime>? scaricatoIl,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (contoId != null) 'conto_id': contoId,
      if (idEsterno != null) 'id_esterno': idEsterno,
      if (banca != null) 'banca': banca,
      if (data != null) 'data': data,
      if (importo != null) 'importo': importo,
      if (beneficiario != null) 'beneficiario': beneficiario,
      if (causale != null) 'causale': causale,
      if (esito != null) 'esito': esito,
      if (transazioneId != null) 'transazione_id': transazioneId,
      if (scaricatoIl != null) 'scaricato_il': scaricatoIl,
      if (rowid != null) 'rowid': rowid,
    });
  }

  StoricoBancaCompanion copyWith({
    Value<String>? id,
    Value<String>? contoId,
    Value<String>? idEsterno,
    Value<String?>? banca,
    Value<DateTime>? data,
    Value<int>? importo,
    Value<String?>? beneficiario,
    Value<String?>? causale,
    Value<EsitoBanca>? esito,
    Value<String?>? transazioneId,
    Value<DateTime?>? scaricatoIl,
    Value<int>? rowid,
  }) {
    return StoricoBancaCompanion(
      id: id ?? this.id,
      contoId: contoId ?? this.contoId,
      idEsterno: idEsterno ?? this.idEsterno,
      banca: banca ?? this.banca,
      data: data ?? this.data,
      importo: importo ?? this.importo,
      beneficiario: beneficiario ?? this.beneficiario,
      causale: causale ?? this.causale,
      esito: esito ?? this.esito,
      transazioneId: transazioneId ?? this.transazioneId,
      scaricatoIl: scaricatoIl ?? this.scaricatoIl,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (contoId.present) {
      map['conto_id'] = Variable<String>(contoId.value);
    }
    if (idEsterno.present) {
      map['id_esterno'] = Variable<String>(idEsterno.value);
    }
    if (banca.present) {
      map['banca'] = Variable<String>(banca.value);
    }
    if (data.present) {
      map['data'] = Variable<String>(
        $StoricoBancaTable.$converterdata.toSql(data.value),
      );
    }
    if (importo.present) {
      map['importo'] = Variable<int>(importo.value);
    }
    if (beneficiario.present) {
      map['beneficiario'] = Variable<String>(beneficiario.value);
    }
    if (causale.present) {
      map['causale'] = Variable<String>(causale.value);
    }
    if (esito.present) {
      map['esito'] = Variable<String>(
        $StoricoBancaTable.$converteresito.toSql(esito.value),
      );
    }
    if (transazioneId.present) {
      map['transazione_id'] = Variable<String>(transazioneId.value);
    }
    if (scaricatoIl.present) {
      map['scaricato_il'] = Variable<DateTime>(scaricatoIl.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('StoricoBancaCompanion(')
          ..write('id: $id, ')
          ..write('contoId: $contoId, ')
          ..write('idEsterno: $idEsterno, ')
          ..write('banca: $banca, ')
          ..write('data: $data, ')
          ..write('importo: $importo, ')
          ..write('beneficiario: $beneficiario, ')
          ..write('causale: $causale, ')
          ..write('esito: $esito, ')
          ..write('transazioneId: $transazioneId, ')
          ..write('scaricatoIl: $scaricatoIl, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$DatabaseDuckySaving extends GeneratedDatabase {
  _$DatabaseDuckySaving(QueryExecutor e) : super(e);
  $DatabaseDuckySavingManager get managers => $DatabaseDuckySavingManager(this);
  late final $ContiTable conti = $ContiTable(this);
  late final $GruppiCategorieTable gruppiCategorie = $GruppiCategorieTable(
    this,
  );
  late final $CategorieTable categorie = $CategorieTable(this);
  late final $AssegnazioniTable assegnazioni = $AssegnazioniTable(this);
  late final $TransazioniTable transazioni = $TransazioniTable(this);
  late final $PartiTransazioneTable partiTransazione = $PartiTransazioneTable(
    this,
  );
  late final $RicorrenzeTable ricorrenze = $RicorrenzeTable(this);
  late final $ScadenzeInAttesaTable scadenzeInAttesa = $ScadenzeInAttesaTable(
    this,
  );
  late final $CollegamentiBancaTable collegamentiBanca =
      $CollegamentiBancaTable(this);
  late final $RegoleBeneficiarioTable regoleBeneficiario =
      $RegoleBeneficiarioTable(this);
  late final $MovimentiDaAbbinareTable movimentiDaAbbinare =
      $MovimentiDaAbbinareTable(this);
  late final $StoricoBancaTable storicoBanca = $StoricoBancaTable(this);
  late final Index idxAssegnazioniMese = Index(
    'idx_assegnazioni_mese',
    'CREATE INDEX idx_assegnazioni_mese ON assegnazioni (mese)',
  );
  late final Index idxTransazioniData = Index(
    'idx_transazioni_data',
    'CREATE INDEX idx_transazioni_data ON transazioni (data)',
  );
  late final Index idxTransazioniContoData = Index(
    'idx_transazioni_conto_data',
    'CREATE INDEX idx_transazioni_conto_data ON transazioni (conto_id, data)',
  );
  late final Index idxTransazioniCategoriaData = Index(
    'idx_transazioni_categoria_data',
    'CREATE INDEX idx_transazioni_categoria_data ON transazioni (categoria_id, data)',
  );
  late final Index idxTransazioniTrasferimento = Index(
    'idx_transazioni_trasferimento',
    'CREATE INDEX idx_transazioni_trasferimento ON transazioni (trasferimento_id)',
  );
  late final Index idxPartiTransazione = Index(
    'idx_parti_transazione',
    'CREATE INDEX idx_parti_transazione ON parti_transazione (transazione_id)',
  );
  late final Index idxPartiCategoria = Index(
    'idx_parti_categoria',
    'CREATE INDEX idx_parti_categoria ON parti_transazione (categoria_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    conti,
    gruppiCategorie,
    categorie,
    assegnazioni,
    transazioni,
    partiTransazione,
    ricorrenze,
    scadenzeInAttesa,
    collegamentiBanca,
    regoleBeneficiario,
    movimentiDaAbbinare,
    storicoBanca,
    idxAssegnazioniMese,
    idxTransazioniData,
    idxTransazioniContoData,
    idxTransazioniCategoriaData,
    idxTransazioniTrasferimento,
    idxPartiTransazione,
    idxPartiCategoria,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'transazioni',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('parti_transazione', kind: UpdateKind.delete)],
    ),
  ]);
  @override
  DriftDatabaseOptions get options =>
      const DriftDatabaseOptions(storeDateTimeAsText: true);
}

typedef $$ContiTableCreateCompanionBuilder = ContiCompanion Function({
  required String id,
  required String nome,
  required TipoConto tipo,
  Value<int> ordine,
  Value<bool> chiuso,
  Value<DateTime?> chiusoIl,
  Value<bool> fuoriBudget,
  Value<int> rowid,
});
typedef $$ContiTableUpdateCompanionBuilder = ContiCompanion Function({
  Value<String> id,
  Value<String> nome,
  Value<TipoConto> tipo,
  Value<int> ordine,
  Value<bool> chiuso,
  Value<DateTime?> chiusoIl,
  Value<bool> fuoriBudget,
  Value<int> rowid,
});

final class $$ContiTableReferences
    extends BaseReferences<_$DatabaseDuckySaving, $ContiTable, Conto> {
  $$ContiTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$TransazioniTable, List<Transazione>>
  _transazioniRefsTable(_$DatabaseDuckySaving db) =>
      MultiTypedResultKey.fromTable(
        db.transazioni,
        aliasName: 'conti__id__transazioni__conto_id',
      );

  $$TransazioniTableProcessedTableManager get transazioniRefs {
    final manager = $$TransazioniTableTableManager(
      $_db,
      $_db.transazioni,
    ).filter((f) => f.contoId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transazioniRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$CollegamentiBancaTable, List<CollegamentoBanca>>
  _collegamentiBancaRefsTable(_$DatabaseDuckySaving db) =>
      MultiTypedResultKey.fromTable(
        db.collegamentiBanca,
        aliasName: 'conti__id__collegamenti_banca__conto_id',
      );

  $$CollegamentiBancaTableProcessedTableManager get collegamentiBancaRefs {
    final manager = $$CollegamentiBancaTableTableManager(
      $_db,
      $_db.collegamentiBanca,
    ).filter((f) => f.contoId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _collegamentiBancaRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $MovimentiDaAbbinareTable,
    List<MovimentoDaAbbinare>
  >
  _movimentiDaAbbinareRefsTable(_$DatabaseDuckySaving db) =>
      MultiTypedResultKey.fromTable(
        db.movimentiDaAbbinare,
        aliasName: 'conti__id__movimenti_da_abbinare__conto_id',
      );

  $$MovimentiDaAbbinareTableProcessedTableManager get movimentiDaAbbinareRefs {
    final manager = $$MovimentiDaAbbinareTableTableManager(
      $_db,
      $_db.movimentiDaAbbinare,
    ).filter((f) => f.contoId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _movimentiDaAbbinareRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ContiTableFilterComposer
    extends Composer<_$DatabaseDuckySaving, $ContiTable> {
  $$ContiTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<TipoConto, TipoConto, String> get tipo =>
      $composableBuilder(
        column: $table.tipo,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get ordine => $composableBuilder(
    column: $table.ordine,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get chiuso => $composableBuilder(
    column: $table.chiuso,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get chiusoIl => $composableBuilder(
    column: $table.chiusoIl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get fuoriBudget => $composableBuilder(
    column: $table.fuoriBudget,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> transazioniRefs(
    Expression<bool> Function($$TransazioniTableFilterComposer f) f,
  ) {
    final $$TransazioniTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transazioni,
      getReferencedColumn: (t) => t.contoId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransazioniTableFilterComposer(
            $db: $db,
            $table: $db.transazioni,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> collegamentiBancaRefs(
    Expression<bool> Function($$CollegamentiBancaTableFilterComposer f) f,
  ) {
    final $$CollegamentiBancaTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.collegamentiBanca,
      getReferencedColumn: (t) => t.contoId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CollegamentiBancaTableFilterComposer(
            $db: $db,
            $table: $db.collegamentiBanca,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> movimentiDaAbbinareRefs(
    Expression<bool> Function($$MovimentiDaAbbinareTableFilterComposer f) f,
  ) {
    final $$MovimentiDaAbbinareTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.movimentiDaAbbinare,
      getReferencedColumn: (t) => t.contoId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MovimentiDaAbbinareTableFilterComposer(
            $db: $db,
            $table: $db.movimentiDaAbbinare,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ContiTableOrderingComposer
    extends Composer<_$DatabaseDuckySaving, $ContiTable> {
  $$ContiTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ordine => $composableBuilder(
    column: $table.ordine,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get chiuso => $composableBuilder(
    column: $table.chiuso,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get chiusoIl => $composableBuilder(
    column: $table.chiusoIl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get fuoriBudget => $composableBuilder(
    column: $table.fuoriBudget,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ContiTableAnnotationComposer
    extends Composer<_$DatabaseDuckySaving, $ContiTable> {
  $$ContiTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nome =>
      $composableBuilder(column: $table.nome, builder: (column) => column);

  GeneratedColumnWithTypeConverter<TipoConto, String> get tipo =>
      $composableBuilder(column: $table.tipo, builder: (column) => column);

  GeneratedColumn<int> get ordine =>
      $composableBuilder(column: $table.ordine, builder: (column) => column);

  GeneratedColumn<bool> get chiuso =>
      $composableBuilder(column: $table.chiuso, builder: (column) => column);

  GeneratedColumn<DateTime> get chiusoIl =>
      $composableBuilder(column: $table.chiusoIl, builder: (column) => column);

  GeneratedColumn<bool> get fuoriBudget => $composableBuilder(
    column: $table.fuoriBudget,
    builder: (column) => column,
  );

  Expression<T> transazioniRefs<T extends Object>(
    Expression<T> Function($$TransazioniTableAnnotationComposer a) f,
  ) {
    final $$TransazioniTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transazioni,
      getReferencedColumn: (t) => t.contoId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransazioniTableAnnotationComposer(
            $db: $db,
            $table: $db.transazioni,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> collegamentiBancaRefs<T extends Object>(
    Expression<T> Function($$CollegamentiBancaTableAnnotationComposer a) f,
  ) {
    final $$CollegamentiBancaTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.collegamentiBanca,
          getReferencedColumn: (t) => t.contoId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$CollegamentiBancaTableAnnotationComposer(
                $db: $db,
                $table: $db.collegamentiBanca,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> movimentiDaAbbinareRefs<T extends Object>(
    Expression<T> Function($$MovimentiDaAbbinareTableAnnotationComposer a) f,
  ) {
    final $$MovimentiDaAbbinareTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.movimentiDaAbbinare,
          getReferencedColumn: (t) => t.contoId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$MovimentiDaAbbinareTableAnnotationComposer(
                $db: $db,
                $table: $db.movimentiDaAbbinare,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$ContiTableTableManager
    extends
        RootTableManager<
          _$DatabaseDuckySaving,
          $ContiTable,
          Conto,
          $$ContiTableFilterComposer,
          $$ContiTableOrderingComposer,
          $$ContiTableAnnotationComposer,
          $$ContiTableCreateCompanionBuilder,
          $$ContiTableUpdateCompanionBuilder,
          (Conto, $$ContiTableReferences),
          Conto,
          PrefetchHooks Function({
            bool transazioniRefs,
            bool collegamentiBancaRefs,
            bool movimentiDaAbbinareRefs,
          })
        > {
  $$ContiTableTableManager(_$DatabaseDuckySaving db, $ContiTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ContiTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ContiTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ContiTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> nome = const Value.absent(),
                Value<TipoConto> tipo = const Value.absent(),
                Value<int> ordine = const Value.absent(),
                Value<bool> chiuso = const Value.absent(),
                Value<DateTime?> chiusoIl = const Value.absent(),
                Value<bool> fuoriBudget = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ContiCompanion(
                id: id,
                nome: nome,
                tipo: tipo,
                ordine: ordine,
                chiuso: chiuso,
                chiusoIl: chiusoIl,
                fuoriBudget: fuoriBudget,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String nome,
                required TipoConto tipo,
                Value<int> ordine = const Value.absent(),
                Value<bool> chiuso = const Value.absent(),
                Value<DateTime?> chiusoIl = const Value.absent(),
                Value<bool> fuoriBudget = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ContiCompanion.insert(
                id: id,
                nome: nome,
                tipo: tipo,
                ordine: ordine,
                chiuso: chiuso,
                chiusoIl: chiusoIl,
                fuoriBudget: fuoriBudget,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ContiTable, Conto>(table),
                  $$ContiTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                transazioniRefs = false,
                collegamentiBancaRefs = false,
                movimentiDaAbbinareRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (transazioniRefs) db.transazioni,
                    if (collegamentiBancaRefs) db.collegamentiBanca,
                    if (movimentiDaAbbinareRefs) db.movimentiDaAbbinare,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (transazioniRefs)
                        await $_getPrefetchedDataByColumns<
                          Conto,
                          $ContiTable,
                          Transazione,
                          $TransazioniTable
                        >(
                          currentTable: table,
                          referencedTable: $$ContiTableReferences
                              ._transazioniRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ContiTableReferences(
                                db,
                                table,
                                p0,
                              ).transazioniRefs,
                          currentColumn: 'id',
                          referencedColumn: 'conto_id',
                          typedResults: items,
                        ),
                      if (collegamentiBancaRefs)
                        await $_getPrefetchedDataByColumns<
                          Conto,
                          $ContiTable,
                          CollegamentoBanca,
                          $CollegamentiBancaTable
                        >(
                          currentTable: table,
                          referencedTable: $$ContiTableReferences
                              ._collegamentiBancaRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ContiTableReferences(
                                db,
                                table,
                                p0,
                              ).collegamentiBancaRefs,
                          currentColumn: 'id',
                          referencedColumn: 'conto_id',
                          typedResults: items,
                        ),
                      if (movimentiDaAbbinareRefs)
                        await $_getPrefetchedDataByColumns<
                          Conto,
                          $ContiTable,
                          MovimentoDaAbbinare,
                          $MovimentiDaAbbinareTable
                        >(
                          currentTable: table,
                          referencedTable: $$ContiTableReferences
                              ._movimentiDaAbbinareRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ContiTableReferences(
                                db,
                                table,
                                p0,
                              ).movimentiDaAbbinareRefs,
                          currentColumn: 'id',
                          referencedColumn: 'conto_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ContiTableProcessedTableManager =
    ProcessedTableManager<
      _$DatabaseDuckySaving,
      $ContiTable,
      Conto,
      $$ContiTableFilterComposer,
      $$ContiTableOrderingComposer,
      $$ContiTableAnnotationComposer,
      $$ContiTableCreateCompanionBuilder,
      $$ContiTableUpdateCompanionBuilder,
      (Conto, $$ContiTableReferences),
      Conto,
      PrefetchHooks Function({
        bool transazioniRefs,
        bool collegamentiBancaRefs,
        bool movimentiDaAbbinareRefs,
      })
    >;
typedef $$GruppiCategorieTableCreateCompanionBuilder =
    GruppiCategorieCompanion Function({
      required String id,
      required String nome,
      Value<int> ordine,
      Value<int> rowid,
    });
typedef $$GruppiCategorieTableUpdateCompanionBuilder =
    GruppiCategorieCompanion Function({
      Value<String> id,
      Value<String> nome,
      Value<int> ordine,
      Value<int> rowid,
    });

final class $$GruppiCategorieTableReferences
    extends
        BaseReferences<
          _$DatabaseDuckySaving,
          $GruppiCategorieTable,
          GruppoCategorie
        > {
  $$GruppiCategorieTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<$CategorieTable, List<Categoria>>
  _categorieRefsTable(_$DatabaseDuckySaving db) =>
      MultiTypedResultKey.fromTable(
        db.categorie,
        aliasName: 'gruppi_categorie__id__categorie__gruppo_id',
      );

  $$CategorieTableProcessedTableManager get categorieRefs {
    final manager = $$CategorieTableTableManager(
      $_db,
      $_db.categorie,
    ).filter((f) => f.gruppoId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_categorieRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$GruppiCategorieTableFilterComposer
    extends Composer<_$DatabaseDuckySaving, $GruppiCategorieTable> {
  $$GruppiCategorieTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ordine => $composableBuilder(
    column: $table.ordine,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> categorieRefs(
    Expression<bool> Function($$CategorieTableFilterComposer f) f,
  ) {
    final $$CategorieTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.gruppoId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableFilterComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$GruppiCategorieTableOrderingComposer
    extends Composer<_$DatabaseDuckySaving, $GruppiCategorieTable> {
  $$GruppiCategorieTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ordine => $composableBuilder(
    column: $table.ordine,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$GruppiCategorieTableAnnotationComposer
    extends Composer<_$DatabaseDuckySaving, $GruppiCategorieTable> {
  $$GruppiCategorieTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nome =>
      $composableBuilder(column: $table.nome, builder: (column) => column);

  GeneratedColumn<int> get ordine =>
      $composableBuilder(column: $table.ordine, builder: (column) => column);

  Expression<T> categorieRefs<T extends Object>(
    Expression<T> Function($$CategorieTableAnnotationComposer a) f,
  ) {
    final $$CategorieTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.gruppoId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableAnnotationComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$GruppiCategorieTableTableManager
    extends
        RootTableManager<
          _$DatabaseDuckySaving,
          $GruppiCategorieTable,
          GruppoCategorie,
          $$GruppiCategorieTableFilterComposer,
          $$GruppiCategorieTableOrderingComposer,
          $$GruppiCategorieTableAnnotationComposer,
          $$GruppiCategorieTableCreateCompanionBuilder,
          $$GruppiCategorieTableUpdateCompanionBuilder,
          (GruppoCategorie, $$GruppiCategorieTableReferences),
          GruppoCategorie,
          PrefetchHooks Function({bool categorieRefs})
        > {
  $$GruppiCategorieTableTableManager(
    _$DatabaseDuckySaving db,
    $GruppiCategorieTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GruppiCategorieTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GruppiCategorieTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GruppiCategorieTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> nome = const Value.absent(),
                Value<int> ordine = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GruppiCategorieCompanion(
                id: id,
                nome: nome,
                ordine: ordine,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String nome,
                Value<int> ordine = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => GruppiCategorieCompanion.insert(
                id: id,
                nome: nome,
                ordine: ordine,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$GruppiCategorieTable, GruppoCategorie>(table),
                  $$GruppiCategorieTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({categorieRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (categorieRefs) db.categorie],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (categorieRefs)
                    await $_getPrefetchedDataByColumns<
                      GruppoCategorie,
                      $GruppiCategorieTable,
                      Categoria,
                      $CategorieTable
                    >(
                      currentTable: table,
                      referencedTable: $$GruppiCategorieTableReferences
                          ._categorieRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$GruppiCategorieTableReferences(
                            db,
                            table,
                            p0,
                          ).categorieRefs,
                      currentColumn: 'id',
                      referencedColumn: 'gruppo_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$GruppiCategorieTableProcessedTableManager =
    ProcessedTableManager<
      _$DatabaseDuckySaving,
      $GruppiCategorieTable,
      GruppoCategorie,
      $$GruppiCategorieTableFilterComposer,
      $$GruppiCategorieTableOrderingComposer,
      $$GruppiCategorieTableAnnotationComposer,
      $$GruppiCategorieTableCreateCompanionBuilder,
      $$GruppiCategorieTableUpdateCompanionBuilder,
      (GruppoCategorie, $$GruppiCategorieTableReferences),
      GruppoCategorie,
      PrefetchHooks Function({bool categorieRefs})
    >;
typedef $$CategorieTableCreateCompanionBuilder = CategorieCompanion Function({
  required String id,
  required String gruppoId,
  required String nome,
  Value<int> ordine,
  Value<bool> nascosta,
  Value<int?> obiettivoImporto,
  Value<int?> obiettivoScadenza,
  Value<GestioneSforamento> sforamento,
  Value<bool> spesaFissa,
  Value<int> rowid,
});
typedef $$CategorieTableUpdateCompanionBuilder = CategorieCompanion Function({
  Value<String> id,
  Value<String> gruppoId,
  Value<String> nome,
  Value<int> ordine,
  Value<bool> nascosta,
  Value<int?> obiettivoImporto,
  Value<int?> obiettivoScadenza,
  Value<GestioneSforamento> sforamento,
  Value<bool> spesaFissa,
  Value<int> rowid,
});

final class $$CategorieTableReferences
    extends BaseReferences<_$DatabaseDuckySaving, $CategorieTable, Categoria> {
  $$CategorieTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $GruppiCategorieTable _gruppoIdTable(_$DatabaseDuckySaving db) => db
      .gruppiCategorie
      .createAlias('categorie__gruppo_id__gruppi_categorie__id');

  $$GruppiCategorieTableProcessedTableManager get gruppoId {
    final $_column = $_itemColumn<String>('gruppo_id')!;

    final manager = $$GruppiCategorieTableTableManager(
      $_db,
      $_db.gruppiCategorie,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_gruppoIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$AssegnazioniTable, List<AssegnazioneMese>>
  _assegnazioniRefsTable(_$DatabaseDuckySaving db) =>
      MultiTypedResultKey.fromTable(
        db.assegnazioni,
        aliasName: 'categorie__id__assegnazioni__categoria_id',
      );

  $$AssegnazioniTableProcessedTableManager get assegnazioniRefs {
    final manager = $$AssegnazioniTableTableManager(
      $_db,
      $_db.assegnazioni,
    ).filter((f) => f.categoriaId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_assegnazioniRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$TransazioniTable, List<Transazione>>
  _transazioniRefsTable(_$DatabaseDuckySaving db) =>
      MultiTypedResultKey.fromTable(
        db.transazioni,
        aliasName: 'categorie__id__transazioni__categoria_id',
      );

  $$TransazioniTableProcessedTableManager get transazioniRefs {
    final manager = $$TransazioniTableTableManager(
      $_db,
      $_db.transazioni,
    ).filter((f) => f.categoriaId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_transazioniRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PartiTransazioneTable, List<ParteTransazione>>
  _partiTransazioneRefsTable(_$DatabaseDuckySaving db) =>
      MultiTypedResultKey.fromTable(
        db.partiTransazione,
        aliasName: 'categorie__id__parti_transazione__categoria_id',
      );

  $$PartiTransazioneTableProcessedTableManager get partiTransazioneRefs {
    final manager = $$PartiTransazioneTableTableManager(
      $_db,
      $_db.partiTransazione,
    ).filter((f) => f.categoriaId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _partiTransazioneRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$RicorrenzeTable, List<Ricorrenza>>
  _ricorrenzeRefsTable(_$DatabaseDuckySaving db) =>
      MultiTypedResultKey.fromTable(
        db.ricorrenze,
        aliasName: 'categorie__id__ricorrenze__categoria_id',
      );

  $$RicorrenzeTableProcessedTableManager get ricorrenzeRefs {
    final manager = $$RicorrenzeTableTableManager(
      $_db,
      $_db.ricorrenze,
    ).filter((f) => f.categoriaId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(_ricorrenzeRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$RegoleBeneficiarioTable, List<RegolaCategoria>>
  _regoleBeneficiarioRefsTable(_$DatabaseDuckySaving db) =>
      MultiTypedResultKey.fromTable(
        db.regoleBeneficiario,
        aliasName: 'categorie__id__regole_beneficiario__categoria_id',
      );

  $$RegoleBeneficiarioTableProcessedTableManager get regoleBeneficiarioRefs {
    final manager = $$RegoleBeneficiarioTableTableManager(
      $_db,
      $_db.regoleBeneficiario,
    ).filter((f) => f.categoriaId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _regoleBeneficiarioRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CategorieTableFilterComposer
    extends Composer<_$DatabaseDuckySaving, $CategorieTable> {
  $$CategorieTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ordine => $composableBuilder(
    column: $table.ordine,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get nascosta => $composableBuilder(
    column: $table.nascosta,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get obiettivoImporto => $composableBuilder(
    column: $table.obiettivoImporto,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get obiettivoScadenza => $composableBuilder(
    column: $table.obiettivoScadenza,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<GestioneSforamento, GestioneSforamento, String>
  get sforamento => $composableBuilder(
    column: $table.sforamento,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<bool> get spesaFissa => $composableBuilder(
    column: $table.spesaFissa,
    builder: (column) => ColumnFilters(column),
  );

  $$GruppiCategorieTableFilterComposer get gruppoId {
    final $$GruppiCategorieTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.gruppoId,
      referencedTable: $db.gruppiCategorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GruppiCategorieTableFilterComposer(
            $db: $db,
            $table: $db.gruppiCategorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> assegnazioniRefs(
    Expression<bool> Function($$AssegnazioniTableFilterComposer f) f,
  ) {
    final $$AssegnazioniTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.assegnazioni,
      getReferencedColumn: (t) => t.categoriaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AssegnazioniTableFilterComposer(
            $db: $db,
            $table: $db.assegnazioni,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> transazioniRefs(
    Expression<bool> Function($$TransazioniTableFilterComposer f) f,
  ) {
    final $$TransazioniTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transazioni,
      getReferencedColumn: (t) => t.categoriaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransazioniTableFilterComposer(
            $db: $db,
            $table: $db.transazioni,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> partiTransazioneRefs(
    Expression<bool> Function($$PartiTransazioneTableFilterComposer f) f,
  ) {
    final $$PartiTransazioneTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.partiTransazione,
      getReferencedColumn: (t) => t.categoriaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiTransazioneTableFilterComposer(
            $db: $db,
            $table: $db.partiTransazione,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> ricorrenzeRefs(
    Expression<bool> Function($$RicorrenzeTableFilterComposer f) f,
  ) {
    final $$RicorrenzeTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ricorrenze,
      getReferencedColumn: (t) => t.categoriaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RicorrenzeTableFilterComposer(
            $db: $db,
            $table: $db.ricorrenze,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> regoleBeneficiarioRefs(
    Expression<bool> Function($$RegoleBeneficiarioTableFilterComposer f) f,
  ) {
    final $$RegoleBeneficiarioTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.regoleBeneficiario,
      getReferencedColumn: (t) => t.categoriaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RegoleBeneficiarioTableFilterComposer(
            $db: $db,
            $table: $db.regoleBeneficiario,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CategorieTableOrderingComposer
    extends Composer<_$DatabaseDuckySaving, $CategorieTable> {
  $$CategorieTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nome => $composableBuilder(
    column: $table.nome,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ordine => $composableBuilder(
    column: $table.ordine,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get nascosta => $composableBuilder(
    column: $table.nascosta,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get obiettivoImporto => $composableBuilder(
    column: $table.obiettivoImporto,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get obiettivoScadenza => $composableBuilder(
    column: $table.obiettivoScadenza,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sforamento => $composableBuilder(
    column: $table.sforamento,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get spesaFissa => $composableBuilder(
    column: $table.spesaFissa,
    builder: (column) => ColumnOrderings(column),
  );

  $$GruppiCategorieTableOrderingComposer get gruppoId {
    final $$GruppiCategorieTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.gruppoId,
      referencedTable: $db.gruppiCategorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GruppiCategorieTableOrderingComposer(
            $db: $db,
            $table: $db.gruppiCategorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CategorieTableAnnotationComposer
    extends Composer<_$DatabaseDuckySaving, $CategorieTable> {
  $$CategorieTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get nome =>
      $composableBuilder(column: $table.nome, builder: (column) => column);

  GeneratedColumn<int> get ordine =>
      $composableBuilder(column: $table.ordine, builder: (column) => column);

  GeneratedColumn<bool> get nascosta =>
      $composableBuilder(column: $table.nascosta, builder: (column) => column);

  GeneratedColumn<int> get obiettivoImporto => $composableBuilder(
    column: $table.obiettivoImporto,
    builder: (column) => column,
  );

  GeneratedColumn<int> get obiettivoScadenza => $composableBuilder(
    column: $table.obiettivoScadenza,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<GestioneSforamento, String> get sforamento =>
      $composableBuilder(
        column: $table.sforamento,
        builder: (column) => column,
      );

  GeneratedColumn<bool> get spesaFissa => $composableBuilder(
    column: $table.spesaFissa,
    builder: (column) => column,
  );

  $$GruppiCategorieTableAnnotationComposer get gruppoId {
    final $$GruppiCategorieTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.gruppoId,
      referencedTable: $db.gruppiCategorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$GruppiCategorieTableAnnotationComposer(
            $db: $db,
            $table: $db.gruppiCategorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> assegnazioniRefs<T extends Object>(
    Expression<T> Function($$AssegnazioniTableAnnotationComposer a) f,
  ) {
    final $$AssegnazioniTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.assegnazioni,
      getReferencedColumn: (t) => t.categoriaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$AssegnazioniTableAnnotationComposer(
            $db: $db,
            $table: $db.assegnazioni,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> transazioniRefs<T extends Object>(
    Expression<T> Function($$TransazioniTableAnnotationComposer a) f,
  ) {
    final $$TransazioniTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.transazioni,
      getReferencedColumn: (t) => t.categoriaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransazioniTableAnnotationComposer(
            $db: $db,
            $table: $db.transazioni,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> partiTransazioneRefs<T extends Object>(
    Expression<T> Function($$PartiTransazioneTableAnnotationComposer a) f,
  ) {
    final $$PartiTransazioneTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.partiTransazione,
      getReferencedColumn: (t) => t.categoriaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiTransazioneTableAnnotationComposer(
            $db: $db,
            $table: $db.partiTransazione,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> ricorrenzeRefs<T extends Object>(
    Expression<T> Function($$RicorrenzeTableAnnotationComposer a) f,
  ) {
    final $$RicorrenzeTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.ricorrenze,
      getReferencedColumn: (t) => t.categoriaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RicorrenzeTableAnnotationComposer(
            $db: $db,
            $table: $db.ricorrenze,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> regoleBeneficiarioRefs<T extends Object>(
    Expression<T> Function($$RegoleBeneficiarioTableAnnotationComposer a) f,
  ) {
    final $$RegoleBeneficiarioTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.regoleBeneficiario,
          getReferencedColumn: (t) => t.categoriaId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$RegoleBeneficiarioTableAnnotationComposer(
                $db: $db,
                $table: $db.regoleBeneficiario,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$CategorieTableTableManager
    extends
        RootTableManager<
          _$DatabaseDuckySaving,
          $CategorieTable,
          Categoria,
          $$CategorieTableFilterComposer,
          $$CategorieTableOrderingComposer,
          $$CategorieTableAnnotationComposer,
          $$CategorieTableCreateCompanionBuilder,
          $$CategorieTableUpdateCompanionBuilder,
          (Categoria, $$CategorieTableReferences),
          Categoria,
          PrefetchHooks Function({
            bool gruppoId,
            bool assegnazioniRefs,
            bool transazioniRefs,
            bool partiTransazioneRefs,
            bool ricorrenzeRefs,
            bool regoleBeneficiarioRefs,
          })
        > {
  $$CategorieTableTableManager(_$DatabaseDuckySaving db, $CategorieTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CategorieTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CategorieTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CategorieTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> gruppoId = const Value.absent(),
                Value<String> nome = const Value.absent(),
                Value<int> ordine = const Value.absent(),
                Value<bool> nascosta = const Value.absent(),
                Value<int?> obiettivoImporto = const Value.absent(),
                Value<int?> obiettivoScadenza = const Value.absent(),
                Value<GestioneSforamento> sforamento = const Value.absent(),
                Value<bool> spesaFissa = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategorieCompanion(
                id: id,
                gruppoId: gruppoId,
                nome: nome,
                ordine: ordine,
                nascosta: nascosta,
                obiettivoImporto: obiettivoImporto,
                obiettivoScadenza: obiettivoScadenza,
                sforamento: sforamento,
                spesaFissa: spesaFissa,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String gruppoId,
                required String nome,
                Value<int> ordine = const Value.absent(),
                Value<bool> nascosta = const Value.absent(),
                Value<int?> obiettivoImporto = const Value.absent(),
                Value<int?> obiettivoScadenza = const Value.absent(),
                Value<GestioneSforamento> sforamento = const Value.absent(),
                Value<bool> spesaFissa = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CategorieCompanion.insert(
                id: id,
                gruppoId: gruppoId,
                nome: nome,
                ordine: ordine,
                nascosta: nascosta,
                obiettivoImporto: obiettivoImporto,
                obiettivoScadenza: obiettivoScadenza,
                sforamento: sforamento,
                spesaFissa: spesaFissa,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CategorieTable, Categoria>(table),
                  $$CategorieTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                gruppoId = false,
                assegnazioniRefs = false,
                transazioniRefs = false,
                partiTransazioneRefs = false,
                ricorrenzeRefs = false,
                regoleBeneficiarioRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (assegnazioniRefs) db.assegnazioni,
                    if (transazioniRefs) db.transazioni,
                    if (partiTransazioneRefs) db.partiTransazione,
                    if (ricorrenzeRefs) db.ricorrenze,
                    if (regoleBeneficiarioRefs) db.regoleBeneficiario,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (gruppoId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.gruppoId,
                            referencedTable: $$CategorieTableReferences
                                ._gruppoIdTable(db),
                            referencedColumn: $$CategorieTableReferences
                                ._gruppoIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (assegnazioniRefs)
                        await $_getPrefetchedDataByColumns<
                          Categoria,
                          $CategorieTable,
                          AssegnazioneMese,
                          $AssegnazioniTable
                        >(
                          currentTable: table,
                          referencedTable: $$CategorieTableReferences
                              ._assegnazioniRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CategorieTableReferences(
                                db,
                                table,
                                p0,
                              ).assegnazioniRefs,
                          currentColumn: 'id',
                          referencedColumn: 'categoria_id',
                          typedResults: items,
                        ),
                      if (transazioniRefs)
                        await $_getPrefetchedDataByColumns<
                          Categoria,
                          $CategorieTable,
                          Transazione,
                          $TransazioniTable
                        >(
                          currentTable: table,
                          referencedTable: $$CategorieTableReferences
                              ._transazioniRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CategorieTableReferences(
                                db,
                                table,
                                p0,
                              ).transazioniRefs,
                          currentColumn: 'id',
                          referencedColumn: 'categoria_id',
                          typedResults: items,
                        ),
                      if (partiTransazioneRefs)
                        await $_getPrefetchedDataByColumns<
                          Categoria,
                          $CategorieTable,
                          ParteTransazione,
                          $PartiTransazioneTable
                        >(
                          currentTable: table,
                          referencedTable: $$CategorieTableReferences
                              ._partiTransazioneRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CategorieTableReferences(
                                db,
                                table,
                                p0,
                              ).partiTransazioneRefs,
                          currentColumn: 'id',
                          referencedColumn: 'categoria_id',
                          typedResults: items,
                        ),
                      if (ricorrenzeRefs)
                        await $_getPrefetchedDataByColumns<
                          Categoria,
                          $CategorieTable,
                          Ricorrenza,
                          $RicorrenzeTable
                        >(
                          currentTable: table,
                          referencedTable: $$CategorieTableReferences
                              ._ricorrenzeRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CategorieTableReferences(
                                db,
                                table,
                                p0,
                              ).ricorrenzeRefs,
                          currentColumn: 'id',
                          referencedColumn: 'categoria_id',
                          typedResults: items,
                        ),
                      if (regoleBeneficiarioRefs)
                        await $_getPrefetchedDataByColumns<
                          Categoria,
                          $CategorieTable,
                          RegolaCategoria,
                          $RegoleBeneficiarioTable
                        >(
                          currentTable: table,
                          referencedTable: $$CategorieTableReferences
                              ._regoleBeneficiarioRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$CategorieTableReferences(
                                db,
                                table,
                                p0,
                              ).regoleBeneficiarioRefs,
                          currentColumn: 'id',
                          referencedColumn: 'categoria_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$CategorieTableProcessedTableManager =
    ProcessedTableManager<
      _$DatabaseDuckySaving,
      $CategorieTable,
      Categoria,
      $$CategorieTableFilterComposer,
      $$CategorieTableOrderingComposer,
      $$CategorieTableAnnotationComposer,
      $$CategorieTableCreateCompanionBuilder,
      $$CategorieTableUpdateCompanionBuilder,
      (Categoria, $$CategorieTableReferences),
      Categoria,
      PrefetchHooks Function({
        bool gruppoId,
        bool assegnazioniRefs,
        bool transazioniRefs,
        bool partiTransazioneRefs,
        bool ricorrenzeRefs,
        bool regoleBeneficiarioRefs,
      })
    >;
typedef $$AssegnazioniTableCreateCompanionBuilder =
    AssegnazioniCompanion Function({
      required String categoriaId,
      required int mese,
      required int importo,
      Value<int> rowid,
    });
typedef $$AssegnazioniTableUpdateCompanionBuilder =
    AssegnazioniCompanion Function({
      Value<String> categoriaId,
      Value<int> mese,
      Value<int> importo,
      Value<int> rowid,
    });

final class $$AssegnazioniTableReferences
    extends
        BaseReferences<
          _$DatabaseDuckySaving,
          $AssegnazioniTable,
          AssegnazioneMese
        > {
  $$AssegnazioniTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $CategorieTable _categoriaIdTable(_$DatabaseDuckySaving db) =>
      db.categorie.createAlias('assegnazioni__categoria_id__categorie__id');

  $$CategorieTableProcessedTableManager get categoriaId {
    final $_column = $_itemColumn<String>('categoria_id')!;

    final manager = $$CategorieTableTableManager(
      $_db,
      $_db.categorie,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoriaIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$AssegnazioniTableFilterComposer
    extends Composer<_$DatabaseDuckySaving, $AssegnazioniTable> {
  $$AssegnazioniTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get mese => $composableBuilder(
    column: $table.mese,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get importo => $composableBuilder(
    column: $table.importo,
    builder: (column) => ColumnFilters(column),
  );

  $$CategorieTableFilterComposer get categoriaId {
    final $$CategorieTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableFilterComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AssegnazioniTableOrderingComposer
    extends Composer<_$DatabaseDuckySaving, $AssegnazioniTable> {
  $$AssegnazioniTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get mese => $composableBuilder(
    column: $table.mese,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get importo => $composableBuilder(
    column: $table.importo,
    builder: (column) => ColumnOrderings(column),
  );

  $$CategorieTableOrderingComposer get categoriaId {
    final $$CategorieTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableOrderingComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AssegnazioniTableAnnotationComposer
    extends Composer<_$DatabaseDuckySaving, $AssegnazioniTable> {
  $$AssegnazioniTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get mese =>
      $composableBuilder(column: $table.mese, builder: (column) => column);

  GeneratedColumn<int> get importo =>
      $composableBuilder(column: $table.importo, builder: (column) => column);

  $$CategorieTableAnnotationComposer get categoriaId {
    final $$CategorieTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableAnnotationComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$AssegnazioniTableTableManager
    extends
        RootTableManager<
          _$DatabaseDuckySaving,
          $AssegnazioniTable,
          AssegnazioneMese,
          $$AssegnazioniTableFilterComposer,
          $$AssegnazioniTableOrderingComposer,
          $$AssegnazioniTableAnnotationComposer,
          $$AssegnazioniTableCreateCompanionBuilder,
          $$AssegnazioniTableUpdateCompanionBuilder,
          (AssegnazioneMese, $$AssegnazioniTableReferences),
          AssegnazioneMese,
          PrefetchHooks Function({bool categoriaId})
        > {
  $$AssegnazioniTableTableManager(
    _$DatabaseDuckySaving db,
    $AssegnazioniTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AssegnazioniTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AssegnazioniTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AssegnazioniTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> categoriaId = const Value.absent(),
                Value<int> mese = const Value.absent(),
                Value<int> importo = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AssegnazioniCompanion(
                categoriaId: categoriaId,
                mese: mese,
                importo: importo,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String categoriaId,
                required int mese,
                required int importo,
                Value<int> rowid = const Value.absent(),
              }) => AssegnazioniCompanion.insert(
                categoriaId: categoriaId,
                mese: mese,
                importo: importo,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AssegnazioniTable, AssegnazioneMese>(table),
                  $$AssegnazioniTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({categoriaId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (categoriaId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.categoriaId,
                        referencedTable: $$AssegnazioniTableReferences
                            ._categoriaIdTable(db),
                        referencedColumn: $$AssegnazioniTableReferences
                            ._categoriaIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$AssegnazioniTableProcessedTableManager =
    ProcessedTableManager<
      _$DatabaseDuckySaving,
      $AssegnazioniTable,
      AssegnazioneMese,
      $$AssegnazioniTableFilterComposer,
      $$AssegnazioniTableOrderingComposer,
      $$AssegnazioniTableAnnotationComposer,
      $$AssegnazioniTableCreateCompanionBuilder,
      $$AssegnazioniTableUpdateCompanionBuilder,
      (AssegnazioneMese, $$AssegnazioniTableReferences),
      AssegnazioneMese,
      PrefetchHooks Function({bool categoriaId})
    >;
typedef $$TransazioniTableCreateCompanionBuilder =
    TransazioniCompanion Function({
      required String id,
      required String contoId,
      required DateTime data,
      required int importo,
      Value<String?> beneficiario,
      Value<String?> categoriaId,
      Value<String?> nota,
      Value<bool> riconciliata,
      Value<String?> trasferimentoId,
      Value<bool> saldoIniziale,
      Value<String?> ricorrenzaId,
      Value<bool> meseSuccessivo,
      Value<String?> idEsterno,
      Value<int> rowid,
    });
typedef $$TransazioniTableUpdateCompanionBuilder =
    TransazioniCompanion Function({
      Value<String> id,
      Value<String> contoId,
      Value<DateTime> data,
      Value<int> importo,
      Value<String?> beneficiario,
      Value<String?> categoriaId,
      Value<String?> nota,
      Value<bool> riconciliata,
      Value<String?> trasferimentoId,
      Value<bool> saldoIniziale,
      Value<String?> ricorrenzaId,
      Value<bool> meseSuccessivo,
      Value<String?> idEsterno,
      Value<int> rowid,
    });

final class $$TransazioniTableReferences
    extends
        BaseReferences<_$DatabaseDuckySaving, $TransazioniTable, Transazione> {
  $$TransazioniTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ContiTable _contoIdTable(_$DatabaseDuckySaving db) =>
      db.conti.createAlias('transazioni__conto_id__conti__id');

  $$ContiTableProcessedTableManager get contoId {
    final $_column = $_itemColumn<String>('conto_id')!;

    final manager = $$ContiTableTableManager(
      $_db,
      $_db.conti,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_contoIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategorieTable _categoriaIdTable(_$DatabaseDuckySaving db) =>
      db.categorie.createAlias('transazioni__categoria_id__categorie__id');

  $$CategorieTableProcessedTableManager? get categoriaId {
    final $_column = $_itemColumn<String>('categoria_id');
    if ($_column == null) return null;
    final manager = $$CategorieTableTableManager(
      $_db,
      $_db.categorie,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoriaIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$PartiTransazioneTable, List<ParteTransazione>>
  _partiTransazioneRefsTable(_$DatabaseDuckySaving db) =>
      MultiTypedResultKey.fromTable(
        db.partiTransazione,
        aliasName: 'transazioni__id__parti_transazione__transazione_id',
      );

  $$PartiTransazioneTableProcessedTableManager get partiTransazioneRefs {
    final manager = $$PartiTransazioneTableTableManager(
      $_db,
      $_db.partiTransazione,
    ).filter((f) => f.transazioneId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _partiTransazioneRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$TransazioniTableFilterComposer
    extends Composer<_$DatabaseDuckySaving, $TransazioniTable> {
  $$TransazioniTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, String> get data =>
      $composableBuilder(
        column: $table.data,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get importo => $composableBuilder(
    column: $table.importo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get beneficiario => $composableBuilder(
    column: $table.beneficiario,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nota => $composableBuilder(
    column: $table.nota,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get riconciliata => $composableBuilder(
    column: $table.riconciliata,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trasferimentoId => $composableBuilder(
    column: $table.trasferimentoId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get saldoIniziale => $composableBuilder(
    column: $table.saldoIniziale,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ricorrenzaId => $composableBuilder(
    column: $table.ricorrenzaId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get meseSuccessivo => $composableBuilder(
    column: $table.meseSuccessivo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get idEsterno => $composableBuilder(
    column: $table.idEsterno,
    builder: (column) => ColumnFilters(column),
  );

  $$ContiTableFilterComposer get contoId {
    final $$ContiTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableFilterComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategorieTableFilterComposer get categoriaId {
    final $$CategorieTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableFilterComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> partiTransazioneRefs(
    Expression<bool> Function($$PartiTransazioneTableFilterComposer f) f,
  ) {
    final $$PartiTransazioneTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.partiTransazione,
      getReferencedColumn: (t) => t.transazioneId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiTransazioneTableFilterComposer(
            $db: $db,
            $table: $db.partiTransazione,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TransazioniTableOrderingComposer
    extends Composer<_$DatabaseDuckySaving, $TransazioniTable> {
  $$TransazioniTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get importo => $composableBuilder(
    column: $table.importo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get beneficiario => $composableBuilder(
    column: $table.beneficiario,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nota => $composableBuilder(
    column: $table.nota,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get riconciliata => $composableBuilder(
    column: $table.riconciliata,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trasferimentoId => $composableBuilder(
    column: $table.trasferimentoId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get saldoIniziale => $composableBuilder(
    column: $table.saldoIniziale,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ricorrenzaId => $composableBuilder(
    column: $table.ricorrenzaId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get meseSuccessivo => $composableBuilder(
    column: $table.meseSuccessivo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get idEsterno => $composableBuilder(
    column: $table.idEsterno,
    builder: (column) => ColumnOrderings(column),
  );

  $$ContiTableOrderingComposer get contoId {
    final $$ContiTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableOrderingComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategorieTableOrderingComposer get categoriaId {
    final $$CategorieTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableOrderingComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$TransazioniTableAnnotationComposer
    extends Composer<_$DatabaseDuckySaving, $TransazioniTable> {
  $$TransazioniTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);

  GeneratedColumn<int> get importo =>
      $composableBuilder(column: $table.importo, builder: (column) => column);

  GeneratedColumn<String> get beneficiario => $composableBuilder(
    column: $table.beneficiario,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nota =>
      $composableBuilder(column: $table.nota, builder: (column) => column);

  GeneratedColumn<bool> get riconciliata => $composableBuilder(
    column: $table.riconciliata,
    builder: (column) => column,
  );

  GeneratedColumn<String> get trasferimentoId => $composableBuilder(
    column: $table.trasferimentoId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get saldoIniziale => $composableBuilder(
    column: $table.saldoIniziale,
    builder: (column) => column,
  );

  GeneratedColumn<String> get ricorrenzaId => $composableBuilder(
    column: $table.ricorrenzaId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get meseSuccessivo => $composableBuilder(
    column: $table.meseSuccessivo,
    builder: (column) => column,
  );

  GeneratedColumn<String> get idEsterno =>
      $composableBuilder(column: $table.idEsterno, builder: (column) => column);

  $$ContiTableAnnotationComposer get contoId {
    final $$ContiTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableAnnotationComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategorieTableAnnotationComposer get categoriaId {
    final $$CategorieTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableAnnotationComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> partiTransazioneRefs<T extends Object>(
    Expression<T> Function($$PartiTransazioneTableAnnotationComposer a) f,
  ) {
    final $$PartiTransazioneTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.partiTransazione,
      getReferencedColumn: (t) => t.transazioneId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PartiTransazioneTableAnnotationComposer(
            $db: $db,
            $table: $db.partiTransazione,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TransazioniTableTableManager
    extends
        RootTableManager<
          _$DatabaseDuckySaving,
          $TransazioniTable,
          Transazione,
          $$TransazioniTableFilterComposer,
          $$TransazioniTableOrderingComposer,
          $$TransazioniTableAnnotationComposer,
          $$TransazioniTableCreateCompanionBuilder,
          $$TransazioniTableUpdateCompanionBuilder,
          (Transazione, $$TransazioniTableReferences),
          Transazione,
          PrefetchHooks Function({
            bool contoId,
            bool categoriaId,
            bool partiTransazioneRefs,
          })
        > {
  $$TransazioniTableTableManager(
    _$DatabaseDuckySaving db,
    $TransazioniTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TransazioniTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TransazioniTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TransazioniTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> contoId = const Value.absent(),
                Value<DateTime> data = const Value.absent(),
                Value<int> importo = const Value.absent(),
                Value<String?> beneficiario = const Value.absent(),
                Value<String?> categoriaId = const Value.absent(),
                Value<String?> nota = const Value.absent(),
                Value<bool> riconciliata = const Value.absent(),
                Value<String?> trasferimentoId = const Value.absent(),
                Value<bool> saldoIniziale = const Value.absent(),
                Value<String?> ricorrenzaId = const Value.absent(),
                Value<bool> meseSuccessivo = const Value.absent(),
                Value<String?> idEsterno = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransazioniCompanion(
                id: id,
                contoId: contoId,
                data: data,
                importo: importo,
                beneficiario: beneficiario,
                categoriaId: categoriaId,
                nota: nota,
                riconciliata: riconciliata,
                trasferimentoId: trasferimentoId,
                saldoIniziale: saldoIniziale,
                ricorrenzaId: ricorrenzaId,
                meseSuccessivo: meseSuccessivo,
                idEsterno: idEsterno,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String contoId,
                required DateTime data,
                required int importo,
                Value<String?> beneficiario = const Value.absent(),
                Value<String?> categoriaId = const Value.absent(),
                Value<String?> nota = const Value.absent(),
                Value<bool> riconciliata = const Value.absent(),
                Value<String?> trasferimentoId = const Value.absent(),
                Value<bool> saldoIniziale = const Value.absent(),
                Value<String?> ricorrenzaId = const Value.absent(),
                Value<bool> meseSuccessivo = const Value.absent(),
                Value<String?> idEsterno = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => TransazioniCompanion.insert(
                id: id,
                contoId: contoId,
                data: data,
                importo: importo,
                beneficiario: beneficiario,
                categoriaId: categoriaId,
                nota: nota,
                riconciliata: riconciliata,
                trasferimentoId: trasferimentoId,
                saldoIniziale: saldoIniziale,
                ricorrenzaId: ricorrenzaId,
                meseSuccessivo: meseSuccessivo,
                idEsterno: idEsterno,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TransazioniTable, Transazione>(table),
                  $$TransazioniTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                contoId = false,
                categoriaId = false,
                partiTransazioneRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (partiTransazioneRefs) db.partiTransazione,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (contoId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.contoId,
                            referencedTable: $$TransazioniTableReferences
                                ._contoIdTable(db),
                            referencedColumn: $$TransazioniTableReferences
                                ._contoIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (categoriaId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.categoriaId,
                            referencedTable: $$TransazioniTableReferences
                                ._categoriaIdTable(db),
                            referencedColumn: $$TransazioniTableReferences
                                ._categoriaIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (partiTransazioneRefs)
                        await $_getPrefetchedDataByColumns<
                          Transazione,
                          $TransazioniTable,
                          ParteTransazione,
                          $PartiTransazioneTable
                        >(
                          currentTable: table,
                          referencedTable: $$TransazioniTableReferences
                              ._partiTransazioneRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$TransazioniTableReferences(
                                db,
                                table,
                                p0,
                              ).partiTransazioneRefs,
                          currentColumn: 'id',
                          referencedColumn: 'transazione_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$TransazioniTableProcessedTableManager =
    ProcessedTableManager<
      _$DatabaseDuckySaving,
      $TransazioniTable,
      Transazione,
      $$TransazioniTableFilterComposer,
      $$TransazioniTableOrderingComposer,
      $$TransazioniTableAnnotationComposer,
      $$TransazioniTableCreateCompanionBuilder,
      $$TransazioniTableUpdateCompanionBuilder,
      (Transazione, $$TransazioniTableReferences),
      Transazione,
      PrefetchHooks Function({
        bool contoId,
        bool categoriaId,
        bool partiTransazioneRefs,
      })
    >;
typedef $$PartiTransazioneTableCreateCompanionBuilder =
    PartiTransazioneCompanion Function({
      required String id,
      required String transazioneId,
      Value<String?> categoriaId,
      required int importo,
      Value<String?> nota,
      Value<int> rowid,
    });
typedef $$PartiTransazioneTableUpdateCompanionBuilder =
    PartiTransazioneCompanion Function({
      Value<String> id,
      Value<String> transazioneId,
      Value<String?> categoriaId,
      Value<int> importo,
      Value<String?> nota,
      Value<int> rowid,
    });

final class $$PartiTransazioneTableReferences
    extends
        BaseReferences<
          _$DatabaseDuckySaving,
          $PartiTransazioneTable,
          ParteTransazione
        > {
  $$PartiTransazioneTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $TransazioniTable _transazioneIdTable(_$DatabaseDuckySaving db) => db
      .transazioni
      .createAlias('parti_transazione__transazione_id__transazioni__id');

  $$TransazioniTableProcessedTableManager get transazioneId {
    final $_column = $_itemColumn<String>('transazione_id')!;

    final manager = $$TransazioniTableTableManager(
      $_db,
      $_db.transazioni,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_transazioneIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategorieTable _categoriaIdTable(_$DatabaseDuckySaving db) => db
      .categorie
      .createAlias('parti_transazione__categoria_id__categorie__id');

  $$CategorieTableProcessedTableManager? get categoriaId {
    final $_column = $_itemColumn<String>('categoria_id');
    if ($_column == null) return null;
    final manager = $$CategorieTableTableManager(
      $_db,
      $_db.categorie,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoriaIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PartiTransazioneTableFilterComposer
    extends Composer<_$DatabaseDuckySaving, $PartiTransazioneTable> {
  $$PartiTransazioneTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get importo => $composableBuilder(
    column: $table.importo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nota => $composableBuilder(
    column: $table.nota,
    builder: (column) => ColumnFilters(column),
  );

  $$TransazioniTableFilterComposer get transazioneId {
    final $$TransazioniTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.transazioneId,
      referencedTable: $db.transazioni,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransazioniTableFilterComposer(
            $db: $db,
            $table: $db.transazioni,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategorieTableFilterComposer get categoriaId {
    final $$CategorieTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableFilterComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PartiTransazioneTableOrderingComposer
    extends Composer<_$DatabaseDuckySaving, $PartiTransazioneTable> {
  $$PartiTransazioneTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get importo => $composableBuilder(
    column: $table.importo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nota => $composableBuilder(
    column: $table.nota,
    builder: (column) => ColumnOrderings(column),
  );

  $$TransazioniTableOrderingComposer get transazioneId {
    final $$TransazioniTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.transazioneId,
      referencedTable: $db.transazioni,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransazioniTableOrderingComposer(
            $db: $db,
            $table: $db.transazioni,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategorieTableOrderingComposer get categoriaId {
    final $$CategorieTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableOrderingComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PartiTransazioneTableAnnotationComposer
    extends Composer<_$DatabaseDuckySaving, $PartiTransazioneTable> {
  $$PartiTransazioneTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get importo =>
      $composableBuilder(column: $table.importo, builder: (column) => column);

  GeneratedColumn<String> get nota =>
      $composableBuilder(column: $table.nota, builder: (column) => column);

  $$TransazioniTableAnnotationComposer get transazioneId {
    final $$TransazioniTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.transazioneId,
      referencedTable: $db.transazioni,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TransazioniTableAnnotationComposer(
            $db: $db,
            $table: $db.transazioni,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategorieTableAnnotationComposer get categoriaId {
    final $$CategorieTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableAnnotationComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PartiTransazioneTableTableManager
    extends
        RootTableManager<
          _$DatabaseDuckySaving,
          $PartiTransazioneTable,
          ParteTransazione,
          $$PartiTransazioneTableFilterComposer,
          $$PartiTransazioneTableOrderingComposer,
          $$PartiTransazioneTableAnnotationComposer,
          $$PartiTransazioneTableCreateCompanionBuilder,
          $$PartiTransazioneTableUpdateCompanionBuilder,
          (ParteTransazione, $$PartiTransazioneTableReferences),
          ParteTransazione,
          PrefetchHooks Function({bool transazioneId, bool categoriaId})
        > {
  $$PartiTransazioneTableTableManager(
    _$DatabaseDuckySaving db,
    $PartiTransazioneTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PartiTransazioneTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PartiTransazioneTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PartiTransazioneTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> transazioneId = const Value.absent(),
                Value<String?> categoriaId = const Value.absent(),
                Value<int> importo = const Value.absent(),
                Value<String?> nota = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PartiTransazioneCompanion(
                id: id,
                transazioneId: transazioneId,
                categoriaId: categoriaId,
                importo: importo,
                nota: nota,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String transazioneId,
                Value<String?> categoriaId = const Value.absent(),
                required int importo,
                Value<String?> nota = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PartiTransazioneCompanion.insert(
                id: id,
                transazioneId: transazioneId,
                categoriaId: categoriaId,
                importo: importo,
                nota: nota,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PartiTransazioneTable, ParteTransazione>(table),
                  $$PartiTransazioneTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({transazioneId = false, categoriaId = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (transazioneId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.transazioneId,
                            referencedTable: $$PartiTransazioneTableReferences
                                ._transazioneIdTable(db),
                            referencedColumn: $$PartiTransazioneTableReferences
                                ._transazioneIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (categoriaId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.categoriaId,
                            referencedTable: $$PartiTransazioneTableReferences
                                ._categoriaIdTable(db),
                            referencedColumn: $$PartiTransazioneTableReferences
                                ._categoriaIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [];
                  },
                );
              },
        ),
      );
}

typedef $$PartiTransazioneTableProcessedTableManager =
    ProcessedTableManager<
      _$DatabaseDuckySaving,
      $PartiTransazioneTable,
      ParteTransazione,
      $$PartiTransazioneTableFilterComposer,
      $$PartiTransazioneTableOrderingComposer,
      $$PartiTransazioneTableAnnotationComposer,
      $$PartiTransazioneTableCreateCompanionBuilder,
      $$PartiTransazioneTableUpdateCompanionBuilder,
      (ParteTransazione, $$PartiTransazioneTableReferences),
      ParteTransazione,
      PrefetchHooks Function({bool transazioneId, bool categoriaId})
    >;
typedef $$RicorrenzeTableCreateCompanionBuilder = RicorrenzeCompanion Function({
  required String id,
  required TipoMovimento tipo,
  required int importo,
  required String contoId,
  Value<String?> versoContoId,
  Value<String?> beneficiario,
  Value<String?> categoriaId,
  Value<String?> nota,
  required Frequenza frequenza,
  required DateTime inizio,
  Value<DateTime?> fine,
  Value<int> generate,
  Value<bool> automatica,
  Value<bool> meseSuccessivo,
  Value<bool> inPausa,
  Value<bool> importoDaBanca,
  Value<int> rowid,
});
typedef $$RicorrenzeTableUpdateCompanionBuilder = RicorrenzeCompanion Function({
  Value<String> id,
  Value<TipoMovimento> tipo,
  Value<int> importo,
  Value<String> contoId,
  Value<String?> versoContoId,
  Value<String?> beneficiario,
  Value<String?> categoriaId,
  Value<String?> nota,
  Value<Frequenza> frequenza,
  Value<DateTime> inizio,
  Value<DateTime?> fine,
  Value<int> generate,
  Value<bool> automatica,
  Value<bool> meseSuccessivo,
  Value<bool> inPausa,
  Value<bool> importoDaBanca,
  Value<int> rowid,
});

final class $$RicorrenzeTableReferences
    extends
        BaseReferences<_$DatabaseDuckySaving, $RicorrenzeTable, Ricorrenza> {
  $$RicorrenzeTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ContiTable _contoIdTable(_$DatabaseDuckySaving db) =>
      db.conti.createAlias('ricorrenze__conto_id__conti__id');

  $$ContiTableProcessedTableManager get contoId {
    final $_column = $_itemColumn<String>('conto_id')!;

    final manager = $$ContiTableTableManager(
      $_db,
      $_db.conti,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_contoIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ContiTable _versoContoIdTable(_$DatabaseDuckySaving db) =>
      db.conti.createAlias('ricorrenze__verso_conto_id__conti__id');

  $$ContiTableProcessedTableManager? get versoContoId {
    final $_column = $_itemColumn<String>('verso_conto_id');
    if ($_column == null) return null;
    final manager = $$ContiTableTableManager(
      $_db,
      $_db.conti,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_versoContoIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $CategorieTable _categoriaIdTable(_$DatabaseDuckySaving db) =>
      db.categorie.createAlias('ricorrenze__categoria_id__categorie__id');

  $$CategorieTableProcessedTableManager? get categoriaId {
    final $_column = $_itemColumn<String>('categoria_id');
    if ($_column == null) return null;
    final manager = $$CategorieTableTableManager(
      $_db,
      $_db.categorie,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoriaIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ScadenzeInAttesaTable, List<ScadenzaInAttesa>>
  _scadenzeInAttesaRefsTable(_$DatabaseDuckySaving db) =>
      MultiTypedResultKey.fromTable(
        db.scadenzeInAttesa,
        aliasName: 'ricorrenze__id__scadenze_in_attesa__ricorrenza_id',
      );

  $$ScadenzeInAttesaTableProcessedTableManager get scadenzeInAttesaRefs {
    final manager = $$ScadenzeInAttesaTableTableManager(
      $_db,
      $_db.scadenzeInAttesa,
    ).filter((f) => f.ricorrenzaId.id.sqlEquals($_itemColumn<String>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _scadenzeInAttesaRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$RicorrenzeTableFilterComposer
    extends Composer<_$DatabaseDuckySaving, $RicorrenzeTable> {
  $$RicorrenzeTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<TipoMovimento, TipoMovimento, String>
  get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnWithTypeConverterFilters(column),
  );

  ColumnFilters<int> get importo => $composableBuilder(
    column: $table.importo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get beneficiario => $composableBuilder(
    column: $table.beneficiario,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nota => $composableBuilder(
    column: $table.nota,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<Frequenza, Frequenza, String> get frequenza =>
      $composableBuilder(
        column: $table.frequenza,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime, DateTime, String> get inizio =>
      $composableBuilder(
        column: $table.inizio,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, String> get fine =>
      $composableBuilder(
        column: $table.fine,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get generate => $composableBuilder(
    column: $table.generate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get automatica => $composableBuilder(
    column: $table.automatica,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get meseSuccessivo => $composableBuilder(
    column: $table.meseSuccessivo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get inPausa => $composableBuilder(
    column: $table.inPausa,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get importoDaBanca => $composableBuilder(
    column: $table.importoDaBanca,
    builder: (column) => ColumnFilters(column),
  );

  $$ContiTableFilterComposer get contoId {
    final $$ContiTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableFilterComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ContiTableFilterComposer get versoContoId {
    final $$ContiTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.versoContoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableFilterComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategorieTableFilterComposer get categoriaId {
    final $$CategorieTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableFilterComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> scadenzeInAttesaRefs(
    Expression<bool> Function($$ScadenzeInAttesaTableFilterComposer f) f,
  ) {
    final $$ScadenzeInAttesaTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.scadenzeInAttesa,
      getReferencedColumn: (t) => t.ricorrenzaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScadenzeInAttesaTableFilterComposer(
            $db: $db,
            $table: $db.scadenzeInAttesa,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RicorrenzeTableOrderingComposer
    extends Composer<_$DatabaseDuckySaving, $RicorrenzeTable> {
  $$RicorrenzeTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get tipo => $composableBuilder(
    column: $table.tipo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get importo => $composableBuilder(
    column: $table.importo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get beneficiario => $composableBuilder(
    column: $table.beneficiario,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nota => $composableBuilder(
    column: $table.nota,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get frequenza => $composableBuilder(
    column: $table.frequenza,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get inizio => $composableBuilder(
    column: $table.inizio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fine => $composableBuilder(
    column: $table.fine,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get generate => $composableBuilder(
    column: $table.generate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get automatica => $composableBuilder(
    column: $table.automatica,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get meseSuccessivo => $composableBuilder(
    column: $table.meseSuccessivo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get inPausa => $composableBuilder(
    column: $table.inPausa,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get importoDaBanca => $composableBuilder(
    column: $table.importoDaBanca,
    builder: (column) => ColumnOrderings(column),
  );

  $$ContiTableOrderingComposer get contoId {
    final $$ContiTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableOrderingComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ContiTableOrderingComposer get versoContoId {
    final $$ContiTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.versoContoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableOrderingComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategorieTableOrderingComposer get categoriaId {
    final $$CategorieTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableOrderingComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RicorrenzeTableAnnotationComposer
    extends Composer<_$DatabaseDuckySaving, $RicorrenzeTable> {
  $$RicorrenzeTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<TipoMovimento, String> get tipo =>
      $composableBuilder(column: $table.tipo, builder: (column) => column);

  GeneratedColumn<int> get importo =>
      $composableBuilder(column: $table.importo, builder: (column) => column);

  GeneratedColumn<String> get beneficiario => $composableBuilder(
    column: $table.beneficiario,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nota =>
      $composableBuilder(column: $table.nota, builder: (column) => column);

  GeneratedColumnWithTypeConverter<Frequenza, String> get frequenza =>
      $composableBuilder(column: $table.frequenza, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, String> get inizio =>
      $composableBuilder(column: $table.inizio, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime?, String> get fine =>
      $composableBuilder(column: $table.fine, builder: (column) => column);

  GeneratedColumn<int> get generate =>
      $composableBuilder(column: $table.generate, builder: (column) => column);

  GeneratedColumn<bool> get automatica => $composableBuilder(
    column: $table.automatica,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get meseSuccessivo => $composableBuilder(
    column: $table.meseSuccessivo,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get inPausa =>
      $composableBuilder(column: $table.inPausa, builder: (column) => column);

  GeneratedColumn<bool> get importoDaBanca => $composableBuilder(
    column: $table.importoDaBanca,
    builder: (column) => column,
  );

  $$ContiTableAnnotationComposer get contoId {
    final $$ContiTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableAnnotationComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ContiTableAnnotationComposer get versoContoId {
    final $$ContiTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.versoContoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableAnnotationComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$CategorieTableAnnotationComposer get categoriaId {
    final $$CategorieTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableAnnotationComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> scadenzeInAttesaRefs<T extends Object>(
    Expression<T> Function($$ScadenzeInAttesaTableAnnotationComposer a) f,
  ) {
    final $$ScadenzeInAttesaTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.scadenzeInAttesa,
      getReferencedColumn: (t) => t.ricorrenzaId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScadenzeInAttesaTableAnnotationComposer(
            $db: $db,
            $table: $db.scadenzeInAttesa,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$RicorrenzeTableTableManager
    extends
        RootTableManager<
          _$DatabaseDuckySaving,
          $RicorrenzeTable,
          Ricorrenza,
          $$RicorrenzeTableFilterComposer,
          $$RicorrenzeTableOrderingComposer,
          $$RicorrenzeTableAnnotationComposer,
          $$RicorrenzeTableCreateCompanionBuilder,
          $$RicorrenzeTableUpdateCompanionBuilder,
          (Ricorrenza, $$RicorrenzeTableReferences),
          Ricorrenza,
          PrefetchHooks Function({
            bool contoId,
            bool versoContoId,
            bool categoriaId,
            bool scadenzeInAttesaRefs,
          })
        > {
  $$RicorrenzeTableTableManager(
    _$DatabaseDuckySaving db,
    $RicorrenzeTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RicorrenzeTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RicorrenzeTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RicorrenzeTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<TipoMovimento> tipo = const Value.absent(),
                Value<int> importo = const Value.absent(),
                Value<String> contoId = const Value.absent(),
                Value<String?> versoContoId = const Value.absent(),
                Value<String?> beneficiario = const Value.absent(),
                Value<String?> categoriaId = const Value.absent(),
                Value<String?> nota = const Value.absent(),
                Value<Frequenza> frequenza = const Value.absent(),
                Value<DateTime> inizio = const Value.absent(),
                Value<DateTime?> fine = const Value.absent(),
                Value<int> generate = const Value.absent(),
                Value<bool> automatica = const Value.absent(),
                Value<bool> meseSuccessivo = const Value.absent(),
                Value<bool> inPausa = const Value.absent(),
                Value<bool> importoDaBanca = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RicorrenzeCompanion(
                id: id,
                tipo: tipo,
                importo: importo,
                contoId: contoId,
                versoContoId: versoContoId,
                beneficiario: beneficiario,
                categoriaId: categoriaId,
                nota: nota,
                frequenza: frequenza,
                inizio: inizio,
                fine: fine,
                generate: generate,
                automatica: automatica,
                meseSuccessivo: meseSuccessivo,
                inPausa: inPausa,
                importoDaBanca: importoDaBanca,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required TipoMovimento tipo,
                required int importo,
                required String contoId,
                Value<String?> versoContoId = const Value.absent(),
                Value<String?> beneficiario = const Value.absent(),
                Value<String?> categoriaId = const Value.absent(),
                Value<String?> nota = const Value.absent(),
                required Frequenza frequenza,
                required DateTime inizio,
                Value<DateTime?> fine = const Value.absent(),
                Value<int> generate = const Value.absent(),
                Value<bool> automatica = const Value.absent(),
                Value<bool> meseSuccessivo = const Value.absent(),
                Value<bool> inPausa = const Value.absent(),
                Value<bool> importoDaBanca = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RicorrenzeCompanion.insert(
                id: id,
                tipo: tipo,
                importo: importo,
                contoId: contoId,
                versoContoId: versoContoId,
                beneficiario: beneficiario,
                categoriaId: categoriaId,
                nota: nota,
                frequenza: frequenza,
                inizio: inizio,
                fine: fine,
                generate: generate,
                automatica: automatica,
                meseSuccessivo: meseSuccessivo,
                inPausa: inPausa,
                importoDaBanca: importoDaBanca,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RicorrenzeTable, Ricorrenza>(table),
                  $$RicorrenzeTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                contoId = false,
                versoContoId = false,
                categoriaId = false,
                scadenzeInAttesaRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (scadenzeInAttesaRefs) db.scadenzeInAttesa,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (contoId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.contoId,
                            referencedTable: $$RicorrenzeTableReferences
                                ._contoIdTable(db),
                            referencedColumn: $$RicorrenzeTableReferences
                                ._contoIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (versoContoId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.versoContoId,
                            referencedTable: $$RicorrenzeTableReferences
                                ._versoContoIdTable(db),
                            referencedColumn: $$RicorrenzeTableReferences
                                ._versoContoIdTable(db)
                                .id,
                          ) as T;
                        }
                        if (categoriaId) {
                          state = state.withJoin(
                            currentTable: table,
                            currentColumn: table.categoriaId,
                            referencedTable: $$RicorrenzeTableReferences
                                ._categoriaIdTable(db),
                            referencedColumn: $$RicorrenzeTableReferences
                                ._categoriaIdTable(db)
                                .id,
                          ) as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (scadenzeInAttesaRefs)
                        await $_getPrefetchedDataByColumns<
                          Ricorrenza,
                          $RicorrenzeTable,
                          ScadenzaInAttesa,
                          $ScadenzeInAttesaTable
                        >(
                          currentTable: table,
                          referencedTable: $$RicorrenzeTableReferences
                              ._scadenzeInAttesaRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$RicorrenzeTableReferences(
                                db,
                                table,
                                p0,
                              ).scadenzeInAttesaRefs,
                          currentColumn: 'id',
                          referencedColumn: 'ricorrenza_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$RicorrenzeTableProcessedTableManager =
    ProcessedTableManager<
      _$DatabaseDuckySaving,
      $RicorrenzeTable,
      Ricorrenza,
      $$RicorrenzeTableFilterComposer,
      $$RicorrenzeTableOrderingComposer,
      $$RicorrenzeTableAnnotationComposer,
      $$RicorrenzeTableCreateCompanionBuilder,
      $$RicorrenzeTableUpdateCompanionBuilder,
      (Ricorrenza, $$RicorrenzeTableReferences),
      Ricorrenza,
      PrefetchHooks Function({
        bool contoId,
        bool versoContoId,
        bool categoriaId,
        bool scadenzeInAttesaRefs,
      })
    >;
typedef $$ScadenzeInAttesaTableCreateCompanionBuilder =
    ScadenzeInAttesaCompanion Function({
      required String id,
      required String ricorrenzaId,
      required DateTime data,
      Value<int> rowid,
    });
typedef $$ScadenzeInAttesaTableUpdateCompanionBuilder =
    ScadenzeInAttesaCompanion Function({
      Value<String> id,
      Value<String> ricorrenzaId,
      Value<DateTime> data,
      Value<int> rowid,
    });

final class $$ScadenzeInAttesaTableReferences
    extends
        BaseReferences<
          _$DatabaseDuckySaving,
          $ScadenzeInAttesaTable,
          ScadenzaInAttesa
        > {
  $$ScadenzeInAttesaTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $RicorrenzeTable _ricorrenzaIdTable(_$DatabaseDuckySaving db) => db
      .ricorrenze
      .createAlias('scadenze_in_attesa__ricorrenza_id__ricorrenze__id');

  $$RicorrenzeTableProcessedTableManager get ricorrenzaId {
    final $_column = $_itemColumn<String>('ricorrenza_id')!;

    final manager = $$RicorrenzeTableTableManager(
      $_db,
      $_db.ricorrenze,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_ricorrenzaIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ScadenzeInAttesaTableFilterComposer
    extends Composer<_$DatabaseDuckySaving, $ScadenzeInAttesaTable> {
  $$ScadenzeInAttesaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, String> get data =>
      $composableBuilder(
        column: $table.data,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  $$RicorrenzeTableFilterComposer get ricorrenzaId {
    final $$RicorrenzeTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.ricorrenzaId,
      referencedTable: $db.ricorrenze,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RicorrenzeTableFilterComposer(
            $db: $db,
            $table: $db.ricorrenze,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ScadenzeInAttesaTableOrderingComposer
    extends Composer<_$DatabaseDuckySaving, $ScadenzeInAttesaTable> {
  $$ScadenzeInAttesaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );

  $$RicorrenzeTableOrderingComposer get ricorrenzaId {
    final $$RicorrenzeTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.ricorrenzaId,
      referencedTable: $db.ricorrenze,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RicorrenzeTableOrderingComposer(
            $db: $db,
            $table: $db.ricorrenze,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ScadenzeInAttesaTableAnnotationComposer
    extends Composer<_$DatabaseDuckySaving, $ScadenzeInAttesaTable> {
  $$ScadenzeInAttesaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);

  $$RicorrenzeTableAnnotationComposer get ricorrenzaId {
    final $$RicorrenzeTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.ricorrenzaId,
      referencedTable: $db.ricorrenze,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RicorrenzeTableAnnotationComposer(
            $db: $db,
            $table: $db.ricorrenze,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ScadenzeInAttesaTableTableManager
    extends
        RootTableManager<
          _$DatabaseDuckySaving,
          $ScadenzeInAttesaTable,
          ScadenzaInAttesa,
          $$ScadenzeInAttesaTableFilterComposer,
          $$ScadenzeInAttesaTableOrderingComposer,
          $$ScadenzeInAttesaTableAnnotationComposer,
          $$ScadenzeInAttesaTableCreateCompanionBuilder,
          $$ScadenzeInAttesaTableUpdateCompanionBuilder,
          (ScadenzaInAttesa, $$ScadenzeInAttesaTableReferences),
          ScadenzaInAttesa,
          PrefetchHooks Function({bool ricorrenzaId})
        > {
  $$ScadenzeInAttesaTableTableManager(
    _$DatabaseDuckySaving db,
    $ScadenzeInAttesaTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScadenzeInAttesaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScadenzeInAttesaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScadenzeInAttesaTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> ricorrenzaId = const Value.absent(),
                Value<DateTime> data = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ScadenzeInAttesaCompanion(
                id: id,
                ricorrenzaId: ricorrenzaId,
                data: data,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String ricorrenzaId,
                required DateTime data,
                Value<int> rowid = const Value.absent(),
              }) => ScadenzeInAttesaCompanion.insert(
                id: id,
                ricorrenzaId: ricorrenzaId,
                data: data,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ScadenzeInAttesaTable, ScadenzaInAttesa>(table),
                  $$ScadenzeInAttesaTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({ricorrenzaId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (ricorrenzaId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.ricorrenzaId,
                        referencedTable: $$ScadenzeInAttesaTableReferences
                            ._ricorrenzaIdTable(db),
                        referencedColumn: $$ScadenzeInAttesaTableReferences
                            ._ricorrenzaIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ScadenzeInAttesaTableProcessedTableManager =
    ProcessedTableManager<
      _$DatabaseDuckySaving,
      $ScadenzeInAttesaTable,
      ScadenzaInAttesa,
      $$ScadenzeInAttesaTableFilterComposer,
      $$ScadenzeInAttesaTableOrderingComposer,
      $$ScadenzeInAttesaTableAnnotationComposer,
      $$ScadenzeInAttesaTableCreateCompanionBuilder,
      $$ScadenzeInAttesaTableUpdateCompanionBuilder,
      (ScadenzaInAttesa, $$ScadenzeInAttesaTableReferences),
      ScadenzaInAttesa,
      PrefetchHooks Function({bool ricorrenzaId})
    >;
typedef $$CollegamentiBancaTableCreateCompanionBuilder =
    CollegamentiBancaCompanion Function({
      required String id,
      required String contoId,
      required String banca,
      required String descrizione,
      required DateTime scadenzaConsenso,
      Value<DateTime?> ultimoScarico,
      Value<DateTime?> dataInizio,
      Value<bool> inizioScelto,
      Value<int> ordine,
      Value<String?> saldi,
      Value<String?> accantonati,
      Value<int> rowid,
    });
typedef $$CollegamentiBancaTableUpdateCompanionBuilder =
    CollegamentiBancaCompanion Function({
      Value<String> id,
      Value<String> contoId,
      Value<String> banca,
      Value<String> descrizione,
      Value<DateTime> scadenzaConsenso,
      Value<DateTime?> ultimoScarico,
      Value<DateTime?> dataInizio,
      Value<bool> inizioScelto,
      Value<int> ordine,
      Value<String?> saldi,
      Value<String?> accantonati,
      Value<int> rowid,
    });

final class $$CollegamentiBancaTableReferences
    extends
        BaseReferences<
          _$DatabaseDuckySaving,
          $CollegamentiBancaTable,
          CollegamentoBanca
        > {
  $$CollegamentiBancaTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ContiTable _contoIdTable(_$DatabaseDuckySaving db) =>
      db.conti.createAlias('collegamenti_banca__conto_id__conti__id');

  $$ContiTableProcessedTableManager get contoId {
    final $_column = $_itemColumn<String>('conto_id')!;

    final manager = $$ContiTableTableManager(
      $_db,
      $_db.conti,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_contoIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$CollegamentiBancaTableFilterComposer
    extends Composer<_$DatabaseDuckySaving, $CollegamentiBancaTable> {
  $$CollegamentiBancaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get banca => $composableBuilder(
    column: $table.banca,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get descrizione => $composableBuilder(
    column: $table.descrizione,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get scadenzaConsenso => $composableBuilder(
    column: $table.scadenzaConsenso,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get ultimoScarico => $composableBuilder(
    column: $table.ultimoScarico,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime?, DateTime, String> get dataInizio =>
      $composableBuilder(
        column: $table.dataInizio,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<bool> get inizioScelto => $composableBuilder(
    column: $table.inizioScelto,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get ordine => $composableBuilder(
    column: $table.ordine,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get saldi => $composableBuilder(
    column: $table.saldi,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get accantonati => $composableBuilder(
    column: $table.accantonati,
    builder: (column) => ColumnFilters(column),
  );

  $$ContiTableFilterComposer get contoId {
    final $$ContiTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableFilterComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CollegamentiBancaTableOrderingComposer
    extends Composer<_$DatabaseDuckySaving, $CollegamentiBancaTable> {
  $$CollegamentiBancaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get banca => $composableBuilder(
    column: $table.banca,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get descrizione => $composableBuilder(
    column: $table.descrizione,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get scadenzaConsenso => $composableBuilder(
    column: $table.scadenzaConsenso,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get ultimoScarico => $composableBuilder(
    column: $table.ultimoScarico,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get dataInizio => $composableBuilder(
    column: $table.dataInizio,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get inizioScelto => $composableBuilder(
    column: $table.inizioScelto,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get ordine => $composableBuilder(
    column: $table.ordine,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get saldi => $composableBuilder(
    column: $table.saldi,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get accantonati => $composableBuilder(
    column: $table.accantonati,
    builder: (column) => ColumnOrderings(column),
  );

  $$ContiTableOrderingComposer get contoId {
    final $$ContiTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableOrderingComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CollegamentiBancaTableAnnotationComposer
    extends Composer<_$DatabaseDuckySaving, $CollegamentiBancaTable> {
  $$CollegamentiBancaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get banca =>
      $composableBuilder(column: $table.banca, builder: (column) => column);

  GeneratedColumn<String> get descrizione => $composableBuilder(
    column: $table.descrizione,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get scadenzaConsenso => $composableBuilder(
    column: $table.scadenzaConsenso,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get ultimoScarico => $composableBuilder(
    column: $table.ultimoScarico,
    builder: (column) => column,
  );

  GeneratedColumnWithTypeConverter<DateTime?, String> get dataInizio =>
      $composableBuilder(
        column: $table.dataInizio,
        builder: (column) => column,
      );

  GeneratedColumn<bool> get inizioScelto => $composableBuilder(
    column: $table.inizioScelto,
    builder: (column) => column,
  );

  GeneratedColumn<int> get ordine =>
      $composableBuilder(column: $table.ordine, builder: (column) => column);

  GeneratedColumn<String> get saldi =>
      $composableBuilder(column: $table.saldi, builder: (column) => column);

  GeneratedColumn<String> get accantonati => $composableBuilder(
    column: $table.accantonati,
    builder: (column) => column,
  );

  $$ContiTableAnnotationComposer get contoId {
    final $$ContiTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableAnnotationComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CollegamentiBancaTableTableManager
    extends
        RootTableManager<
          _$DatabaseDuckySaving,
          $CollegamentiBancaTable,
          CollegamentoBanca,
          $$CollegamentiBancaTableFilterComposer,
          $$CollegamentiBancaTableOrderingComposer,
          $$CollegamentiBancaTableAnnotationComposer,
          $$CollegamentiBancaTableCreateCompanionBuilder,
          $$CollegamentiBancaTableUpdateCompanionBuilder,
          (CollegamentoBanca, $$CollegamentiBancaTableReferences),
          CollegamentoBanca,
          PrefetchHooks Function({bool contoId})
        > {
  $$CollegamentiBancaTableTableManager(
    _$DatabaseDuckySaving db,
    $CollegamentiBancaTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CollegamentiBancaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CollegamentiBancaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CollegamentiBancaTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> contoId = const Value.absent(),
                Value<String> banca = const Value.absent(),
                Value<String> descrizione = const Value.absent(),
                Value<DateTime> scadenzaConsenso = const Value.absent(),
                Value<DateTime?> ultimoScarico = const Value.absent(),
                Value<DateTime?> dataInizio = const Value.absent(),
                Value<bool> inizioScelto = const Value.absent(),
                Value<int> ordine = const Value.absent(),
                Value<String?> saldi = const Value.absent(),
                Value<String?> accantonati = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollegamentiBancaCompanion(
                id: id,
                contoId: contoId,
                banca: banca,
                descrizione: descrizione,
                scadenzaConsenso: scadenzaConsenso,
                ultimoScarico: ultimoScarico,
                dataInizio: dataInizio,
                inizioScelto: inizioScelto,
                ordine: ordine,
                saldi: saldi,
                accantonati: accantonati,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String contoId,
                required String banca,
                required String descrizione,
                required DateTime scadenzaConsenso,
                Value<DateTime?> ultimoScarico = const Value.absent(),
                Value<DateTime?> dataInizio = const Value.absent(),
                Value<bool> inizioScelto = const Value.absent(),
                Value<int> ordine = const Value.absent(),
                Value<String?> saldi = const Value.absent(),
                Value<String?> accantonati = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollegamentiBancaCompanion.insert(
                id: id,
                contoId: contoId,
                banca: banca,
                descrizione: descrizione,
                scadenzaConsenso: scadenzaConsenso,
                ultimoScarico: ultimoScarico,
                dataInizio: dataInizio,
                inizioScelto: inizioScelto,
                ordine: ordine,
                saldi: saldi,
                accantonati: accantonati,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CollegamentiBancaTable, CollegamentoBanca>(
                    table,
                  ),
                  $$CollegamentiBancaTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({contoId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (contoId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.contoId,
                        referencedTable: $$CollegamentiBancaTableReferences
                            ._contoIdTable(db),
                        referencedColumn: $$CollegamentiBancaTableReferences
                            ._contoIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$CollegamentiBancaTableProcessedTableManager =
    ProcessedTableManager<
      _$DatabaseDuckySaving,
      $CollegamentiBancaTable,
      CollegamentoBanca,
      $$CollegamentiBancaTableFilterComposer,
      $$CollegamentiBancaTableOrderingComposer,
      $$CollegamentiBancaTableAnnotationComposer,
      $$CollegamentiBancaTableCreateCompanionBuilder,
      $$CollegamentiBancaTableUpdateCompanionBuilder,
      (CollegamentoBanca, $$CollegamentiBancaTableReferences),
      CollegamentoBanca,
      PrefetchHooks Function({bool contoId})
    >;
typedef $$RegoleBeneficiarioTableCreateCompanionBuilder =
    RegoleBeneficiarioCompanion Function({
      required String id,
      required String testo,
      required String categoriaId,
      Value<int> rowid,
    });
typedef $$RegoleBeneficiarioTableUpdateCompanionBuilder =
    RegoleBeneficiarioCompanion Function({
      Value<String> id,
      Value<String> testo,
      Value<String> categoriaId,
      Value<int> rowid,
    });

final class $$RegoleBeneficiarioTableReferences
    extends
        BaseReferences<
          _$DatabaseDuckySaving,
          $RegoleBeneficiarioTable,
          RegolaCategoria
        > {
  $$RegoleBeneficiarioTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $CategorieTable _categoriaIdTable(_$DatabaseDuckySaving db) => db
      .categorie
      .createAlias('regole_beneficiario__categoria_id__categorie__id');

  $$CategorieTableProcessedTableManager get categoriaId {
    final $_column = $_itemColumn<String>('categoria_id')!;

    final manager = $$CategorieTableTableManager(
      $_db,
      $_db.categorie,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_categoriaIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$RegoleBeneficiarioTableFilterComposer
    extends Composer<_$DatabaseDuckySaving, $RegoleBeneficiarioTable> {
  $$RegoleBeneficiarioTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get testo => $composableBuilder(
    column: $table.testo,
    builder: (column) => ColumnFilters(column),
  );

  $$CategorieTableFilterComposer get categoriaId {
    final $$CategorieTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableFilterComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RegoleBeneficiarioTableOrderingComposer
    extends Composer<_$DatabaseDuckySaving, $RegoleBeneficiarioTable> {
  $$RegoleBeneficiarioTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get testo => $composableBuilder(
    column: $table.testo,
    builder: (column) => ColumnOrderings(column),
  );

  $$CategorieTableOrderingComposer get categoriaId {
    final $$CategorieTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableOrderingComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RegoleBeneficiarioTableAnnotationComposer
    extends Composer<_$DatabaseDuckySaving, $RegoleBeneficiarioTable> {
  $$RegoleBeneficiarioTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get testo =>
      $composableBuilder(column: $table.testo, builder: (column) => column);

  $$CategorieTableAnnotationComposer get categoriaId {
    final $$CategorieTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.categoriaId,
      referencedTable: $db.categorie,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CategorieTableAnnotationComposer(
            $db: $db,
            $table: $db.categorie,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RegoleBeneficiarioTableTableManager
    extends
        RootTableManager<
          _$DatabaseDuckySaving,
          $RegoleBeneficiarioTable,
          RegolaCategoria,
          $$RegoleBeneficiarioTableFilterComposer,
          $$RegoleBeneficiarioTableOrderingComposer,
          $$RegoleBeneficiarioTableAnnotationComposer,
          $$RegoleBeneficiarioTableCreateCompanionBuilder,
          $$RegoleBeneficiarioTableUpdateCompanionBuilder,
          (RegolaCategoria, $$RegoleBeneficiarioTableReferences),
          RegolaCategoria,
          PrefetchHooks Function({bool categoriaId})
        > {
  $$RegoleBeneficiarioTableTableManager(
    _$DatabaseDuckySaving db,
    $RegoleBeneficiarioTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RegoleBeneficiarioTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RegoleBeneficiarioTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RegoleBeneficiarioTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> testo = const Value.absent(),
                Value<String> categoriaId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RegoleBeneficiarioCompanion(
                id: id,
                testo: testo,
                categoriaId: categoriaId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String testo,
                required String categoriaId,
                Value<int> rowid = const Value.absent(),
              }) => RegoleBeneficiarioCompanion.insert(
                id: id,
                testo: testo,
                categoriaId: categoriaId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RegoleBeneficiarioTable, RegolaCategoria>(table),
                  $$RegoleBeneficiarioTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({categoriaId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (categoriaId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.categoriaId,
                        referencedTable: $$RegoleBeneficiarioTableReferences
                            ._categoriaIdTable(db),
                        referencedColumn: $$RegoleBeneficiarioTableReferences
                            ._categoriaIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$RegoleBeneficiarioTableProcessedTableManager =
    ProcessedTableManager<
      _$DatabaseDuckySaving,
      $RegoleBeneficiarioTable,
      RegolaCategoria,
      $$RegoleBeneficiarioTableFilterComposer,
      $$RegoleBeneficiarioTableOrderingComposer,
      $$RegoleBeneficiarioTableAnnotationComposer,
      $$RegoleBeneficiarioTableCreateCompanionBuilder,
      $$RegoleBeneficiarioTableUpdateCompanionBuilder,
      (RegolaCategoria, $$RegoleBeneficiarioTableReferences),
      RegolaCategoria,
      PrefetchHooks Function({bool categoriaId})
    >;
typedef $$MovimentiDaAbbinareTableCreateCompanionBuilder =
    MovimentiDaAbbinareCompanion Function({
      required String id,
      required String contoId,
      required String idEsterno,
      required DateTime data,
      required int importo,
      Value<String?> beneficiario,
      Value<String?> causale,
      required String candidati,
      Value<int> rowid,
    });
typedef $$MovimentiDaAbbinareTableUpdateCompanionBuilder =
    MovimentiDaAbbinareCompanion Function({
      Value<String> id,
      Value<String> contoId,
      Value<String> idEsterno,
      Value<DateTime> data,
      Value<int> importo,
      Value<String?> beneficiario,
      Value<String?> causale,
      Value<String> candidati,
      Value<int> rowid,
    });

final class $$MovimentiDaAbbinareTableReferences
    extends
        BaseReferences<
          _$DatabaseDuckySaving,
          $MovimentiDaAbbinareTable,
          MovimentoDaAbbinare
        > {
  $$MovimentiDaAbbinareTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ContiTable _contoIdTable(_$DatabaseDuckySaving db) =>
      db.conti.createAlias('movimenti_da_abbinare__conto_id__conti__id');

  $$ContiTableProcessedTableManager get contoId {
    final $_column = $_itemColumn<String>('conto_id')!;

    final manager = $$ContiTableTableManager(
      $_db,
      $_db.conti,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_contoIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$MovimentiDaAbbinareTableFilterComposer
    extends Composer<_$DatabaseDuckySaving, $MovimentiDaAbbinareTable> {
  $$MovimentiDaAbbinareTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get idEsterno => $composableBuilder(
    column: $table.idEsterno,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, String> get data =>
      $composableBuilder(
        column: $table.data,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get importo => $composableBuilder(
    column: $table.importo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get beneficiario => $composableBuilder(
    column: $table.beneficiario,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get causale => $composableBuilder(
    column: $table.causale,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get candidati => $composableBuilder(
    column: $table.candidati,
    builder: (column) => ColumnFilters(column),
  );

  $$ContiTableFilterComposer get contoId {
    final $$ContiTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableFilterComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MovimentiDaAbbinareTableOrderingComposer
    extends Composer<_$DatabaseDuckySaving, $MovimentiDaAbbinareTable> {
  $$MovimentiDaAbbinareTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get idEsterno => $composableBuilder(
    column: $table.idEsterno,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get importo => $composableBuilder(
    column: $table.importo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get beneficiario => $composableBuilder(
    column: $table.beneficiario,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get causale => $composableBuilder(
    column: $table.causale,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get candidati => $composableBuilder(
    column: $table.candidati,
    builder: (column) => ColumnOrderings(column),
  );

  $$ContiTableOrderingComposer get contoId {
    final $$ContiTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableOrderingComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MovimentiDaAbbinareTableAnnotationComposer
    extends Composer<_$DatabaseDuckySaving, $MovimentiDaAbbinareTable> {
  $$MovimentiDaAbbinareTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get idEsterno =>
      $composableBuilder(column: $table.idEsterno, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);

  GeneratedColumn<int> get importo =>
      $composableBuilder(column: $table.importo, builder: (column) => column);

  GeneratedColumn<String> get beneficiario => $composableBuilder(
    column: $table.beneficiario,
    builder: (column) => column,
  );

  GeneratedColumn<String> get causale =>
      $composableBuilder(column: $table.causale, builder: (column) => column);

  GeneratedColumn<String> get candidati =>
      $composableBuilder(column: $table.candidati, builder: (column) => column);

  $$ContiTableAnnotationComposer get contoId {
    final $$ContiTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.contoId,
      referencedTable: $db.conti,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ContiTableAnnotationComposer(
            $db: $db,
            $table: $db.conti,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MovimentiDaAbbinareTableTableManager
    extends
        RootTableManager<
          _$DatabaseDuckySaving,
          $MovimentiDaAbbinareTable,
          MovimentoDaAbbinare,
          $$MovimentiDaAbbinareTableFilterComposer,
          $$MovimentiDaAbbinareTableOrderingComposer,
          $$MovimentiDaAbbinareTableAnnotationComposer,
          $$MovimentiDaAbbinareTableCreateCompanionBuilder,
          $$MovimentiDaAbbinareTableUpdateCompanionBuilder,
          (MovimentoDaAbbinare, $$MovimentiDaAbbinareTableReferences),
          MovimentoDaAbbinare,
          PrefetchHooks Function({bool contoId})
        > {
  $$MovimentiDaAbbinareTableTableManager(
    _$DatabaseDuckySaving db,
    $MovimentiDaAbbinareTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MovimentiDaAbbinareTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MovimentiDaAbbinareTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$MovimentiDaAbbinareTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> contoId = const Value.absent(),
                Value<String> idEsterno = const Value.absent(),
                Value<DateTime> data = const Value.absent(),
                Value<int> importo = const Value.absent(),
                Value<String?> beneficiario = const Value.absent(),
                Value<String?> causale = const Value.absent(),
                Value<String> candidati = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MovimentiDaAbbinareCompanion(
                id: id,
                contoId: contoId,
                idEsterno: idEsterno,
                data: data,
                importo: importo,
                beneficiario: beneficiario,
                causale: causale,
                candidati: candidati,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String contoId,
                required String idEsterno,
                required DateTime data,
                required int importo,
                Value<String?> beneficiario = const Value.absent(),
                Value<String?> causale = const Value.absent(),
                required String candidati,
                Value<int> rowid = const Value.absent(),
              }) => MovimentiDaAbbinareCompanion.insert(
                id: id,
                contoId: contoId,
                idEsterno: idEsterno,
                data: data,
                importo: importo,
                beneficiario: beneficiario,
                causale: causale,
                candidati: candidati,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MovimentiDaAbbinareTable, MovimentoDaAbbinare>(
                    table,
                  ),
                  $$MovimentiDaAbbinareTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({contoId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (contoId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.contoId,
                        referencedTable: $$MovimentiDaAbbinareTableReferences
                            ._contoIdTable(db),
                        referencedColumn: $$MovimentiDaAbbinareTableReferences
                            ._contoIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$MovimentiDaAbbinareTableProcessedTableManager =
    ProcessedTableManager<
      _$DatabaseDuckySaving,
      $MovimentiDaAbbinareTable,
      MovimentoDaAbbinare,
      $$MovimentiDaAbbinareTableFilterComposer,
      $$MovimentiDaAbbinareTableOrderingComposer,
      $$MovimentiDaAbbinareTableAnnotationComposer,
      $$MovimentiDaAbbinareTableCreateCompanionBuilder,
      $$MovimentiDaAbbinareTableUpdateCompanionBuilder,
      (MovimentoDaAbbinare, $$MovimentiDaAbbinareTableReferences),
      MovimentoDaAbbinare,
      PrefetchHooks Function({bool contoId})
    >;
typedef $$StoricoBancaTableCreateCompanionBuilder =
    StoricoBancaCompanion Function({
      required String id,
      required String contoId,
      required String idEsterno,
      Value<String?> banca,
      required DateTime data,
      required int importo,
      Value<String?> beneficiario,
      Value<String?> causale,
      required EsitoBanca esito,
      Value<String?> transazioneId,
      Value<DateTime?> scaricatoIl,
      Value<int> rowid,
    });
typedef $$StoricoBancaTableUpdateCompanionBuilder =
    StoricoBancaCompanion Function({
      Value<String> id,
      Value<String> contoId,
      Value<String> idEsterno,
      Value<String?> banca,
      Value<DateTime> data,
      Value<int> importo,
      Value<String?> beneficiario,
      Value<String?> causale,
      Value<EsitoBanca> esito,
      Value<String?> transazioneId,
      Value<DateTime?> scaricatoIl,
      Value<int> rowid,
    });

class $$StoricoBancaTableFilterComposer
    extends Composer<_$DatabaseDuckySaving, $StoricoBancaTable> {
  $$StoricoBancaTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contoId => $composableBuilder(
    column: $table.contoId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get idEsterno => $composableBuilder(
    column: $table.idEsterno,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get banca => $composableBuilder(
    column: $table.banca,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<DateTime, DateTime, String> get data =>
      $composableBuilder(
        column: $table.data,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<int> get importo => $composableBuilder(
    column: $table.importo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get beneficiario => $composableBuilder(
    column: $table.beneficiario,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get causale => $composableBuilder(
    column: $table.causale,
    builder: (column) => ColumnFilters(column),
  );

  ColumnWithTypeConverterFilters<EsitoBanca, EsitoBanca, String> get esito =>
      $composableBuilder(
        column: $table.esito,
        builder: (column) => ColumnWithTypeConverterFilters(column),
      );

  ColumnFilters<String> get transazioneId => $composableBuilder(
    column: $table.transazioneId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get scaricatoIl => $composableBuilder(
    column: $table.scaricatoIl,
    builder: (column) => ColumnFilters(column),
  );
}

class $$StoricoBancaTableOrderingComposer
    extends Composer<_$DatabaseDuckySaving, $StoricoBancaTable> {
  $$StoricoBancaTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contoId => $composableBuilder(
    column: $table.contoId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get idEsterno => $composableBuilder(
    column: $table.idEsterno,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get banca => $composableBuilder(
    column: $table.banca,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get data => $composableBuilder(
    column: $table.data,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get importo => $composableBuilder(
    column: $table.importo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get beneficiario => $composableBuilder(
    column: $table.beneficiario,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get causale => $composableBuilder(
    column: $table.causale,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get esito => $composableBuilder(
    column: $table.esito,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get transazioneId => $composableBuilder(
    column: $table.transazioneId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get scaricatoIl => $composableBuilder(
    column: $table.scaricatoIl,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$StoricoBancaTableAnnotationComposer
    extends Composer<_$DatabaseDuckySaving, $StoricoBancaTable> {
  $$StoricoBancaTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get contoId =>
      $composableBuilder(column: $table.contoId, builder: (column) => column);

  GeneratedColumn<String> get idEsterno =>
      $composableBuilder(column: $table.idEsterno, builder: (column) => column);

  GeneratedColumn<String> get banca =>
      $composableBuilder(column: $table.banca, builder: (column) => column);

  GeneratedColumnWithTypeConverter<DateTime, String> get data =>
      $composableBuilder(column: $table.data, builder: (column) => column);

  GeneratedColumn<int> get importo =>
      $composableBuilder(column: $table.importo, builder: (column) => column);

  GeneratedColumn<String> get beneficiario => $composableBuilder(
    column: $table.beneficiario,
    builder: (column) => column,
  );

  GeneratedColumn<String> get causale =>
      $composableBuilder(column: $table.causale, builder: (column) => column);

  GeneratedColumnWithTypeConverter<EsitoBanca, String> get esito =>
      $composableBuilder(column: $table.esito, builder: (column) => column);

  GeneratedColumn<String> get transazioneId => $composableBuilder(
    column: $table.transazioneId,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get scaricatoIl => $composableBuilder(
    column: $table.scaricatoIl,
    builder: (column) => column,
  );
}

class $$StoricoBancaTableTableManager
    extends
        RootTableManager<
          _$DatabaseDuckySaving,
          $StoricoBancaTable,
          MovimentoStorico,
          $$StoricoBancaTableFilterComposer,
          $$StoricoBancaTableOrderingComposer,
          $$StoricoBancaTableAnnotationComposer,
          $$StoricoBancaTableCreateCompanionBuilder,
          $$StoricoBancaTableUpdateCompanionBuilder,
          (
            MovimentoStorico,
            BaseReferences<
              _$DatabaseDuckySaving,
              $StoricoBancaTable,
              MovimentoStorico
            >,
          ),
          MovimentoStorico,
          PrefetchHooks Function()
        > {
  $$StoricoBancaTableTableManager(
    _$DatabaseDuckySaving db,
    $StoricoBancaTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$StoricoBancaTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$StoricoBancaTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$StoricoBancaTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> contoId = const Value.absent(),
                Value<String> idEsterno = const Value.absent(),
                Value<String?> banca = const Value.absent(),
                Value<DateTime> data = const Value.absent(),
                Value<int> importo = const Value.absent(),
                Value<String?> beneficiario = const Value.absent(),
                Value<String?> causale = const Value.absent(),
                Value<EsitoBanca> esito = const Value.absent(),
                Value<String?> transazioneId = const Value.absent(),
                Value<DateTime?> scaricatoIl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoricoBancaCompanion(
                id: id,
                contoId: contoId,
                idEsterno: idEsterno,
                banca: banca,
                data: data,
                importo: importo,
                beneficiario: beneficiario,
                causale: causale,
                esito: esito,
                transazioneId: transazioneId,
                scaricatoIl: scaricatoIl,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String contoId,
                required String idEsterno,
                Value<String?> banca = const Value.absent(),
                required DateTime data,
                required int importo,
                Value<String?> beneficiario = const Value.absent(),
                Value<String?> causale = const Value.absent(),
                required EsitoBanca esito,
                Value<String?> transazioneId = const Value.absent(),
                Value<DateTime?> scaricatoIl = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => StoricoBancaCompanion.insert(
                id: id,
                contoId: contoId,
                idEsterno: idEsterno,
                banca: banca,
                data: data,
                importo: importo,
                beneficiario: beneficiario,
                causale: causale,
                esito: esito,
                transazioneId: transazioneId,
                scaricatoIl: scaricatoIl,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$StoricoBancaTable, MovimentoStorico>(table),
                  BaseReferences<
                    _$DatabaseDuckySaving,
                    $StoricoBancaTable,
                    MovimentoStorico
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$StoricoBancaTableProcessedTableManager =
    ProcessedTableManager<
      _$DatabaseDuckySaving,
      $StoricoBancaTable,
      MovimentoStorico,
      $$StoricoBancaTableFilterComposer,
      $$StoricoBancaTableOrderingComposer,
      $$StoricoBancaTableAnnotationComposer,
      $$StoricoBancaTableCreateCompanionBuilder,
      $$StoricoBancaTableUpdateCompanionBuilder,
      (
        MovimentoStorico,
        BaseReferences<
          _$DatabaseDuckySaving,
          $StoricoBancaTable,
          MovimentoStorico
        >,
      ),
      MovimentoStorico,
      PrefetchHooks Function()
    >;

class $DatabaseDuckySavingManager {
  final _$DatabaseDuckySaving _db;
  $DatabaseDuckySavingManager(this._db);
  $$ContiTableTableManager get conti =>
      $$ContiTableTableManager(_db, _db.conti);
  $$GruppiCategorieTableTableManager get gruppiCategorie =>
      $$GruppiCategorieTableTableManager(_db, _db.gruppiCategorie);
  $$CategorieTableTableManager get categorie =>
      $$CategorieTableTableManager(_db, _db.categorie);
  $$AssegnazioniTableTableManager get assegnazioni =>
      $$AssegnazioniTableTableManager(_db, _db.assegnazioni);
  $$TransazioniTableTableManager get transazioni =>
      $$TransazioniTableTableManager(_db, _db.transazioni);
  $$PartiTransazioneTableTableManager get partiTransazione =>
      $$PartiTransazioneTableTableManager(_db, _db.partiTransazione);
  $$RicorrenzeTableTableManager get ricorrenze =>
      $$RicorrenzeTableTableManager(_db, _db.ricorrenze);
  $$ScadenzeInAttesaTableTableManager get scadenzeInAttesa =>
      $$ScadenzeInAttesaTableTableManager(_db, _db.scadenzeInAttesa);
  $$CollegamentiBancaTableTableManager get collegamentiBanca =>
      $$CollegamentiBancaTableTableManager(_db, _db.collegamentiBanca);
  $$RegoleBeneficiarioTableTableManager get regoleBeneficiario =>
      $$RegoleBeneficiarioTableTableManager(_db, _db.regoleBeneficiario);
  $$MovimentiDaAbbinareTableTableManager get movimentiDaAbbinare =>
      $$MovimentiDaAbbinareTableTableManager(_db, _db.movimentiDaAbbinare);
  $$StoricoBancaTableTableManager get storicoBanca =>
      $$StoricoBancaTableTableManager(_db, _db.storicoBanca);
}
