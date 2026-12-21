// SPDX-License-Identifier: GPL-3.0-or-later
/// Nomi di conti, gruppi, categorie e beneficiari proposti all'inizio e nei
/// dati di esempio, nella lingua corrente.
///
/// Il codice li scrive in italiano (sono anche le chiavi con cui i test li
/// ritrovano); con la lingua inglese [nomeEsempio] dà la traduzione, che è
/// quella che finisce nel budget.
library;

import '../core/lingua.dart';

const _inglese = {
  // Conti
  'Conto corrente': 'Checking account',
  'Conto deposito': 'Savings account',
  'Contanti': 'Cash',
  'Carta di credito': 'Credit card',
  // Gruppi
  'Spese fisse': 'Fixed costs',
  'Vita quotidiana': 'Daily life',
  'Obiettivi': 'Goals',
  // Categorie
  'Affitto': 'Rent',
  'Bollette': 'Utilities',
  'Internet e telefono': 'Internet and phone',
  'Abbonamenti': 'Subscriptions',
  'Spesa alimentare': 'Groceries',
  'Trasporti': 'Transport',
  'Ristoranti e bar': 'Restaurants and cafes',
  'Casa e igiene': 'Home and hygiene',
  'Fondo emergenze': 'Emergency fund',
  'Vacanze': 'Holidays',
  'Vacanze estate': 'Summer holiday',
  'Assicurazione auto': 'Car insurance',
  'Regali di Natale': 'Christmas gifts',
  'Regali': 'Gifts',
  // Beneficiari e note
  'Stipendio': 'Salary',
  'Prelievo bancomat': 'ATM withdrawal',
  'Proprietario': 'Landlord',
  'Fornitore energia': 'Energy supplier',
  'Operatore telefonico': 'Phone provider',
  'Servizi in streaming': 'Streaming services',
  'Supermercato': 'Supermarket',
  'Mercato rionale': 'Local market',
  'Abbonamento bus': 'Bus pass',
  'Taxi': 'Taxi',
  'Distributore': 'Petrol station',
  'Bar del centro': 'Cafe downtown',
  'Pizzeria': 'Pizzeria',
  'Drogheria': 'Drugstore',
  'Libreria': 'Bookshop',
};

/// [nome] (in italiano) nella lingua corrente.
String nomeEsempio(String nome) =>
    Lingua.inglese ? (_inglese[nome] ?? nome) : nome;
