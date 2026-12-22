import 'dart:async';

import 'package:flutter/foundation.dart' show ChangeNotifier;

import '../models/contact.dart';
import '../models/udhar_entry.dart';
import '../services/udhar_service.dart';

class UdharController extends ChangeNotifier {
  UdharController({UdharService? service}) : _service = service ?? UdharService() {
    _subscribe();
  }

  final UdharService _service;

  StreamSubscription<List<Contact>>? _contactSub;
  StreamSubscription<List<UdharEntry>>? _entrySub;

  bool _isDisposed = false;
  bool _contactsLoaded = false;
  bool _entriesLoaded = false;
  String? _errorMessage;

  List<Contact> _contacts = const [];
  List<UdharEntry> _entries = const [];
  final Map<String, Contact> _contactById = {};
  final Map<String, List<UdharEntry>> _entriesByContact = {};
  final Map<String, double> _givenByContact = {};
  final Map<String, double> _takenByContact = {};
  final Map<String, int> _outstandingCountByContact = {};
  double _totalGiven = 0;
  double _totalTaken = 0;

  bool get isLoading => !_contactsLoaded || !_entriesLoaded;
  bool get hasError => _errorMessage != null;
  String? get errorMessage => _errorMessage;
  List<Contact> get contacts => _contacts;
  List<UdharEntry> get entries => _entries;
  double get totalGiven => _totalGiven;
  double get totalTaken => _totalTaken;
  double get netBalance => _totalGiven - _totalTaken;
  bool get isSettled => _totalGiven < 0.01 && _totalTaken < 0.01;

  Contact? contactById(String? id) => id == null ? null : _contactById[id];

  List<UdharEntry> entriesForContact(String contactId) =>
      _entriesByContact[contactId] ?? const [];

  double givenForContact(String contactId) => _givenByContact[contactId] ?? 0;

  double takenForContact(String contactId) => _takenByContact[contactId] ?? 0;

  double netForContact(String contactId) =>
      givenForContact(contactId) - takenForContact(contactId);

  int outstandingCountForContact(String contactId) =>
      _outstandingCountByContact[contactId] ?? 0;

  void _subscribe() {
    _contactSub?.cancel();
    _contactSub = _service.getContactsStream().listen(
      (contacts) {
        if (_isDisposed) return;
        _contacts = contacts;
        _contactById
          ..clear()
          ..addEntries(contacts.map((item) => MapEntry(item.id, item)));
        _contactsLoaded = true;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (Object error) {
        if (_isDisposed) return;
        _contactsLoaded = true;
        _errorMessage = error.toString();
        notifyListeners();
      },
    );

    _entrySub?.cancel();
    _entrySub = _service.getEntriesStream().listen(
      (entries) {
        if (_isDisposed) return;
        _entries = entries;
        _recomputeBalances();
        _entriesLoaded = true;
        _errorMessage = null;
        notifyListeners();
      },
      onError: (Object error) {
        if (_isDisposed) return;
        _entriesLoaded = true;
        _errorMessage = error.toString();
        notifyListeners();
      },
    );
  }

  void _recomputeBalances() {
    _entriesByContact.clear();
    _givenByContact.clear();
    _takenByContact.clear();
    _outstandingCountByContact.clear();
    _totalGiven = 0;
    _totalTaken = 0;

    for (final entry in _entries) {
      _entriesByContact.putIfAbsent(entry.contactId, () => []).add(entry);
      final outstanding = entry.outstanding;
      if (outstanding <= 0) continue;
      if (entry.isGiven) {
        _givenByContact[entry.contactId] =
            (_givenByContact[entry.contactId] ?? 0) + outstanding;
        _totalGiven += outstanding;
      } else if (entry.isTaken) {
        _takenByContact[entry.contactId] =
            (_takenByContact[entry.contactId] ?? 0) + outstanding;
        _totalTaken += outstanding;
      }
      _outstandingCountByContact[entry.contactId] =
          (_outstandingCountByContact[entry.contactId] ?? 0) + 1;
    }
  }

  Future<void> refresh() async {
    _contactsLoaded = false;
    _entriesLoaded = false;
    _errorMessage = null;
    notifyListeners();
    _subscribe();
  }

  Future<Contact> createContact({
    required String name,
    String? phone,
    String? upiId,
    int avatarColorIndex = 0,
  }) {
    final contact = Contact(
      id: '',
      name: name.trim(),
      phone: _clean(phone),
      upiId: _clean(upiId),
      avatarColorIndex: avatarColorIndex,
      createdAt: DateTime.now(),
    );
    return _service.addContact(contact);
  }

  Future<void> updateContact(Contact contact) {
    return _service.updateContact(
      Contact(
        id: contact.id,
        name: contact.name.trim(),
        phone: _clean(contact.phone),
        upiId: _clean(contact.upiId),
        avatarColorIndex: contact.avatarColorIndex,
        createdAt: contact.createdAt,
      ),
    );
  }

  Future<void> deleteContact(String id) => _service.deleteContact(id);

  Future<UdharEntry> addEntry({
    required String contactId,
    required String direction,
    required double amount,
    DateTime? dueDate,
    String? notes,
  }) {
    if (amount <= 0) {
      throw ArgumentError.value(amount, 'amount', 'Must be greater than zero');
    }
    if (direction != 'give' && direction != 'take') {
      throw ArgumentError.value(direction, 'direction', 'Must be give or take');
    }

    final entry = UdharEntry(
      id: '',
      contactId: contactId,
      direction: direction,
      amount: amount,
      notes: _clean(notes),
      dueDate: dueDate,
      createdAt: DateTime.now(),
    );
    return _service.addEntry(entry);
  }

  Future<void> deleteEntry(String id) => _service.deleteEntry(id);

  Future<void> settleEntry({
    required UdharEntry entry,
    required Contact contact,
    required double amount,
    required String paymentMethod,
  }) {
    return _service.settleEntry(
      entryId: entry.id,
      paymentAmount: amount,
      contactName: contact.name,
      paymentMethod: paymentMethod,
    );
  }

  String? _clean(String? value) {
    final text = value?.trim();
    return text == null || text.isEmpty ? null : text;
  }

  @override
  void dispose() {
    _isDisposed = true;
    _contactSub?.cancel();
    _entrySub?.cancel();
    super.dispose();
  }
}
