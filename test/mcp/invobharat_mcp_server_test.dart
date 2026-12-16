import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:invobharat/mcp/invobharat_mcp_server.dart';
import 'package:sqlite3/sqlite3.dart';

Database _createTestDb() {
  final db = sqlite3.openInMemory();
  db.execute('''
    CREATE TABLE business_profiles (
      id TEXT PRIMARY KEY,
      company_name TEXT NOT NULL,
      address TEXT NOT NULL,
      gstin TEXT NOT NULL,
      email TEXT NOT NULL,
      phone TEXT NOT NULL,
      state TEXT NOT NULL,
      color_value INTEGER NOT NULL,
      invoice_series TEXT NOT NULL,
      invoice_sequence INTEGER NOT NULL,
      terms_and_conditions TEXT NOT NULL,
      default_notes TEXT NOT NULL,
      currency_symbol TEXT NOT NULL,
      bank_name TEXT NOT NULL,
      account_no TEXT NOT NULL,
      ifsc_code TEXT NOT NULL,
      branch TEXT NOT NULL,
      pan TEXT NOT NULL,
      is_composition_dealer INTEGER NOT NULL DEFAULT 0
    );
  ''');
  db.execute('''
    CREATE TABLE clients (
      id TEXT PRIMARY KEY,
      profile_id TEXT NOT NULL,
      name TEXT NOT NULL,
      address TEXT NOT NULL,
      gstin TEXT NOT NULL,
      pan TEXT NOT NULL,
      state TEXT NOT NULL,
      state_code TEXT NOT NULL,
      email TEXT NOT NULL,
      phone TEXT NOT NULL,
      notes TEXT
    );
  ''');
  db.execute('''
    CREATE TABLE invoices (
      id TEXT PRIMARY KEY,
      profile_id TEXT NOT NULL,
      client_id TEXT,
      invoice_no TEXT NOT NULL,
      type TEXT NOT NULL DEFAULT 'invoice',
      invoice_date INTEGER NOT NULL,
      due_date INTEGER,
      place_of_supply TEXT NOT NULL,
      style TEXT NOT NULL DEFAULT 'Modern',
      reverse_charge TEXT NOT NULL DEFAULT 'N',
      payment_terms TEXT NOT NULL,
      comments TEXT NOT NULL,
      bank_name TEXT NOT NULL,
      account_no TEXT NOT NULL,
      ifsc_code TEXT NOT NULL,
      branch TEXT NOT NULL,
      supplier_name TEXT,
      supplier_address TEXT,
      supplier_gstin TEXT,
      supplier_email TEXT,
      supplier_phone TEXT,
      supplier_state TEXT,
      receiver_name TEXT,
      receiver_address TEXT,
      receiver_gstin TEXT,
      receiver_state TEXT,
      receiver_email TEXT,
      receiver_phone TEXT,
      status TEXT NOT NULL DEFAULT 'Draft',
      discount_amount REAL NOT NULL DEFAULT 0.0,
      currency TEXT NOT NULL DEFAULT 'INR',
      supply_type TEXT NOT NULL DEFAULT 'regular',
      deleted_at INTEGER
    );
  ''');
  db.execute('''
    CREATE TABLE invoice_items (
      id TEXT PRIMARY KEY,
      invoice_id TEXT NOT NULL,
      description TEXT NOT NULL,
      sac_code TEXT NOT NULL,
      code_type TEXT NOT NULL,
      year TEXT NOT NULL,
      amount REAL NOT NULL,
      discount REAL NOT NULL,
      quantity REAL NOT NULL,
      unit TEXT NOT NULL,
      gst_rate REAL NOT NULL,
      cess_rate REAL NOT NULL DEFAULT 0.0
    );
  ''');
  db.execute('''
    CREATE TABLE payments (
      id TEXT PRIMARY KEY,
      invoice_id TEXT NOT NULL,
      amount REAL NOT NULL,
      date INTEGER NOT NULL,
      method TEXT NOT NULL,
      notes TEXT,
      tds_deducted REAL NOT NULL DEFAULT 0.0
    );
  ''');

  db.execute(
    'INSERT INTO business_profiles VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
    [
      'prof-1',
      'InvoTech Labs',
      'Pune, MH',
      '27AAAAA0000A1Z5',
      'hi@invotech.in',
      '9999999999',
      'Maharashtra',
      0xFF009688,
      'INV-',
      1,
      'Net 15',
      'Thank you',
      '₹',
      'HDFC',
      '123456',
      'HDFC0001',
      'Pune',
      'AAAAA0000A',
      0,
    ],
  );
  return db;
}

Map<String, dynamic> _call(
  final InvoBharatMcpServer server,
  final String name,
  final Map<String, dynamic> args,
) {
  final raw = server.handleJsonLine(
    jsonEncode({
      'jsonrpc': '2.0',
      'id': 1,
      'method': 'tools/call',
      'params': {'name': name, 'arguments': args},
    }),
  )!;
  final decoded = jsonDecode(raw) as Map<String, dynamic>;
  final result = decoded['result'] as Map<String, dynamic>;
  expect(result['isError'], isNot(true), reason: result.toString());
  final text = (result['content'] as List).first['text'] as String;
  return jsonDecode(text) as Map<String, dynamic>;
}

void main() {
  late Database db;
  late InvoBharatMcpServer server;

  setUp(() {
    db = _createTestDb();
    server = InvoBharatMcpServer(db);
  });

  tearDown(() => db.close());

  test('initialize and tools/list respond with MCP protocol metadata', () {
    final initRaw = server.handleJsonLine(
      jsonEncode({'jsonrpc': '2.0', 'id': 1, 'method': 'initialize'}),
    )!;
    final init = jsonDecode(initRaw) as Map<String, dynamic>;
    expect(init['result']['serverInfo']['name'], 'invobharat-mcp');

    final listRaw = server.handleJsonLine(
      jsonEncode({'jsonrpc': '2.0', 'id': 2, 'method': 'tools/list'}),
    )!;
    final list = jsonDecode(listRaw) as Map<String, dynamic>;
    final tools = (list['result']['tools'] as List)
        .map((final t) => t['name'])
        .toList();
    expect(
      tools,
      containsAll(['list_profiles', 'create_draft_invoice', 'record_payment']),
    );
  });

  test(
    'read-write flow: upsert client, create draft invoice, record TDS payment, summaries',
    () {
      final client = _call(server, 'upsert_client', {
        'profileId': 'prof-1',
        'name': 'Acme Corp',
        'gstin': '27BBBBB1111B1Z5',
        'state': 'Maharashtra',
      });
      final clientId = client['clientId'] as String;

      final clients = _call(server, 'list_clients', {'query': 'Acme'});
      expect((clients['clients'] as List).length, 1);

      final draft = _call(server, 'create_draft_invoice', {
        'profileId': 'prof-1',
        'clientId': clientId,
        'invoiceDate': '2026-05-10',
        'items': [
          {'description': 'Consulting', 'amount': 10000, 'gstRate': 18},
        ],
      });
      expect(draft['invoiceNo'], 'INV-001');
      expect(draft['grandTotal'], 11800.0);
      final invoiceId = draft['invoiceId'] as String;

      _call(server, 'record_payment', {
        'invoiceId': invoiceId,
        'amount': 10800.0,
        'tdsDeducted': 1000.0,
        'date': '2026-05-15',
        'paymentMode': 'Bank Transfer',
      });

      final details = _call(server, 'get_invoice_details', {
        'invoiceId': invoiceId,
      });
      expect(details['summary']['balanceDue'], 0.0);
      expect(details['summary']['tdsDeducted'], 1000.0);

      final tds = _call(server, 'get_tds_26as_summary', {
        'financialYear': 'FY 2026-27',
      });
      expect(tds['totalTdsDeducted'], 1000.0);

      final gst = _call(server, 'get_gst_summary', {
        'financialYear': 'FY 2026-27',
      });
      expect(gst['cgst'], 900.0);
      expect(gst['sgst'], 900.0);
      expect(gst['igst'], 0.0);
    },
  );
}
