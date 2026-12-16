import 'dart:convert';
import 'package:sqlite3/sqlite3.dart';
import 'package:uuid/uuid.dart';

class InvoBharatMcpServer {
  final Database db;
  static const _uuid = Uuid();

  InvoBharatMcpServer(this.db);

  /// Handles a single JSON-RPC 2.0 request line and returns a JSON-encoded
  /// response string, or `null` for notifications that expect no reply.
  String? handleJsonLine(final String line) {
    final trimmed = line.trim();
    if (trimmed.isEmpty) return null;

    dynamic decoded;
    try {
      decoded = jsonDecode(trimmed);
    } catch (e) {
      return jsonEncode({
        'jsonrpc': '2.0',
        'id': null,
        'error': {'code': -32700, 'message': 'Parse error: $e'},
      });
    }

    if (decoded is! Map<String, dynamic>) {
      return jsonEncode({
        'jsonrpc': '2.0',
        'id': null,
        'error': {'code': -32600, 'message': 'Invalid Request'},
      });
    }

    final id = decoded['id'];
    final method = decoded['method'];
    final params =
        (decoded['params'] as Map?)?.cast<String, dynamic>() ??
        const <String, dynamic>{};

    if (method is! String) {
      return _error(id, -32600, 'Missing or invalid method');
    }

    // Notifications (no id) do not receive a JSON-RPC response.
    if (id == null) {
      return null;
    }

    try {
      switch (method) {
        case 'initialize':
          return _result(id, {
            'protocolVersion': '2024-11-05',
            'serverInfo': {'name': 'invobharat-mcp', 'version': '1.0.0'},
            'capabilities': {'tools': {}},
          });
        case 'ping':
          return _result(id, <String, dynamic>{});
        case 'tools/list':
          return _result(id, {'tools': _toolDefinitions});
        case 'tools/call':
          final name = params['name'] as String?;
          final args =
              (params['arguments'] as Map?)?.cast<String, dynamic>() ??
              const <String, dynamic>{};
          if (name == null || name.isEmpty) {
            return _error(id, -32602, 'Tool name is required');
          }
          return _result(id, _callTool(name, args));
        default:
          return _error(id, -32601, 'Method not found: $method');
      }
    } catch (e) {
      return _error(id, -32000, e.toString());
    }
  }

  Map<String, dynamic> _callTool(
    final String name,
    final Map<String, dynamic> args,
  ) {
    try {
      final data = switch (name) {
        'list_profiles' => _listProfiles(),
        'list_clients' => _listClients(args),
        'upsert_client' => _upsertClient(args),
        'list_invoices' => _listInvoices(args),
        'get_invoice_details' => _getInvoiceDetails(args),
        'create_draft_invoice' => _createDraftInvoice(args),
        'record_payment' => _recordPayment(args),
        'get_tds_26as_summary' => _getTdsSummary(args),
        'get_gst_summary' => _getGstSummary(args),
        _ => throw ArgumentError('Unknown tool: $name'),
      };
      return {
        'content': [
          {
            'type': 'text',
            'text': const JsonEncoder.withIndent('  ').convert(data),
          },
        ],
      };
    } catch (e) {
      return {
        'isError': true,
        'content': [
          {'type': 'text', 'text': 'Error: $e'},
        ],
      };
    }
  }

  // ── Tool Implementations ─────────────────────────────────────────────────

  Map<String, dynamic> _listProfiles() {
    final rows = db.select(
      'SELECT id, company_name, gstin, pan, state, currency_symbol, invoice_series, invoice_sequence, is_composition_dealer '
      'FROM business_profiles ORDER BY company_name ASC',
    );
    return {
      'profiles': [
        for (final r in rows)
          {
            'id': r['id'],
            'companyName': r['company_name'],
            'gstin': r['gstin'],
            'pan': r['pan'],
            'state': r['state'],
            'currencySymbol': r['currency_symbol'],
            'invoiceSeries': r['invoice_series'],
            'invoiceSequence': r['invoice_sequence'],
            'isCompositionDealer':
                (r['is_composition_dealer'] as int? ?? 0) == 1,
          },
      ],
    };
  }

  Map<String, dynamic> _listClients(final Map<String, dynamic> args) {
    final profileId = args['profileId'] as String?;
    final query = (args['query'] as String?)?.trim();
    final limit = (args['limit'] as num?)?.toInt() ?? 50;

    final where = <String>[];
    final params = <Object?>[];
    if (profileId != null && profileId.isNotEmpty) {
      where.add('profile_id = ?');
      params.add(profileId);
    }
    if (query != null && query.isNotEmpty) {
      where.add('(LOWER(name) LIKE ? OR LOWER(gstin) LIKE ?)');
      final q = '%${query.toLowerCase()}%';
      params.addAll([q, q]);
    }

    final whereSql = where.isEmpty ? '' : 'WHERE ${where.join(' AND ')}';
    params.add(limit);

    final rows = db.select(
      'SELECT id, profile_id, name, gstin, pan, state, state_code, email, phone, address '
      'FROM clients $whereSql ORDER BY name ASC LIMIT ?',
      params,
    );

    return {
      'clients': [
        for (final r in rows)
          {
            'id': r['id'],
            'profileId': r['profile_id'],
            'name': r['name'],
            'gstin': r['gstin'],
            'pan': r['pan'],
            'state': r['state'],
            'stateCode': r['state_code'],
            'email': r['email'],
            'phone': r['phone'],
            'address': r['address'],
          },
      ],
    };
  }

  Map<String, dynamic> _upsertClient(final Map<String, dynamic> args) {
    final profileId = _requireString(args, 'profileId');
    final name = _requireString(args, 'name');
    final existingId = args['id'] as String?;
    final id = (existingId != null && existingId.isNotEmpty)
        ? existingId
        : _uuid.v4();

    final exists = db.select('SELECT id FROM clients WHERE id = ?', [
      id,
    ]).isNotEmpty;

    final gstin = (args['gstin'] as String? ?? '').trim().toUpperCase();
    final pan = (args['pan'] as String? ?? '').trim().toUpperCase();
    final address = (args['address'] as String? ?? '').trim();
    final state = (args['state'] as String? ?? '').trim();
    final stateCode = (args['stateCode'] as String? ?? '').trim();
    final email = (args['email'] as String? ?? '').trim();
    final phone = (args['phone'] as String? ?? '').trim();
    final notes = args['notes'] as String?;

    if (exists) {
      db.execute(
        'UPDATE clients SET name = ?, address = ?, gstin = ?, pan = ?, state = ?, state_code = ?, email = ?, phone = ?, notes = ? WHERE id = ?',
        [name, address, gstin, pan, state, stateCode, email, phone, notes, id],
      );
    } else {
      db.execute(
        'INSERT INTO clients (id, profile_id, name, address, gstin, pan, state, state_code, email, phone, notes) '
        'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          id,
          profileId,
          name,
          address,
          gstin,
          pan,
          state,
          stateCode,
          email,
          phone,
          notes,
        ],
      );
    }

    return {
      'status': exists ? 'updated' : 'created',
      'clientId': id,
      'name': name,
    };
  }

  Map<String, dynamic> _listInvoices(final Map<String, dynamic> args) {
    final profileId = args['profileId'] as String?;
    final status = args['status'] as String?;
    final clientName = (args['clientName'] as String?)?.trim();
    final limit = (args['limit'] as num?)?.toInt() ?? 50;

    final where = <String>['deleted_at IS NULL'];
    final params = <Object?>[];

    if (profileId != null && profileId.isNotEmpty) {
      where.add('profile_id = ?');
      params.add(profileId);
    }
    if (status != null && status.isNotEmpty) {
      where.add('LOWER(status) = ?');
      params.add(status.toLowerCase());
    }
    if (clientName != null && clientName.isNotEmpty) {
      where.add('LOWER(receiver_name) LIKE ?');
      params.add('%${clientName.toLowerCase()}%');
    }

    params.add(limit);

    final rows = db.select(
      'SELECT id, profile_id, invoice_no, type, invoice_date, due_date, status, receiver_name, receiver_gstin, discount_amount, currency '
      'FROM invoices WHERE ${where.join(' AND ')} ORDER BY invoice_date DESC LIMIT ?',
      params,
    );

    final result = <Map<String, dynamic>>[];
    for (final r in rows) {
      final invId = r['id'] as String;
      final totals = _computeInvoiceTotals(
        invId,
        discountAmount: (r['discount_amount'] as num?)?.toDouble() ?? 0.0,
      );
      final paid = _computeInvoicePayments(invId);
      final grandTotal = totals['grandTotal']!;
      final settled = paid['totalSettled']!;
      final balanceDue = (grandTotal - settled).clamp(0.0, double.infinity);

      result.add({
        'id': invId,
        'profileId': r['profile_id'],
        'invoiceNo': r['invoice_no'],
        'type': r['type'],
        'invoiceDate': _epochToIso(r['invoice_date'] as int),
        'dueDate': r['due_date'] != null
            ? _epochToIso(r['due_date'] as int)
            : null,
        'status': r['status'],
        'clientName': r['receiver_name'] ?? '',
        'clientGstin': r['receiver_gstin'] ?? '',
        'currency': r['currency'] ?? 'INR',
        'taxableValue': _round2(totals['taxable']!),
        'grandTotal': _round2(grandTotal),
        'cashPaid': _round2(paid['cashPaid']!),
        'tdsDeducted': _round2(paid['tdsDeducted']!),
        'balanceDue': _round2(balanceDue),
      });
    }

    return {'count': result.length, 'invoices': result};
  }

  Map<String, dynamic> _getInvoiceDetails(final Map<String, dynamic> args) {
    final invoiceId = args['invoiceId'] as String?;
    final invoiceNo = args['invoiceNo'] as String?;
    if ((invoiceId == null || invoiceId.isEmpty) &&
        (invoiceNo == null || invoiceNo.isEmpty)) {
      throw ArgumentError('Either invoiceId or invoiceNo is required');
    }

    final rows = invoiceId != null && invoiceId.isNotEmpty
        ? db.select(
            'SELECT * FROM invoices WHERE id = ? AND deleted_at IS NULL',
            [invoiceId],
          )
        : db.select(
            'SELECT * FROM invoices WHERE invoice_no = ? AND deleted_at IS NULL',
            [invoiceNo],
          );

    if (rows.isEmpty) {
      throw StateError('Invoice not found');
    }
    final inv = rows.first;
    final id = inv['id'] as String;

    final itemRows = db.select(
      'SELECT id, description, sac_code, code_type, amount, discount, quantity, unit, gst_rate, cess_rate '
      'FROM invoice_items WHERE invoice_id = ?',
      [id],
    );
    final payRows = db.select(
      'SELECT id, amount, date, method, notes, tds_deducted FROM payments WHERE invoice_id = ? ORDER BY date DESC',
      [id],
    );

    final totals = _computeInvoiceTotals(
      id,
      discountAmount: (inv['discount_amount'] as num?)?.toDouble() ?? 0.0,
    );
    final paid = _computeInvoicePayments(id);

    return {
      'id': id,
      'invoiceNo': inv['invoice_no'],
      'type': inv['type'],
      'status': inv['status'],
      'invoiceDate': _epochToIso(inv['invoice_date'] as int),
      'dueDate': inv['due_date'] != null
          ? _epochToIso(inv['due_date'] as int)
          : null,
      'placeOfSupply': inv['place_of_supply'],
      'reverseCharge': inv['reverse_charge'],
      'supplyType': inv['supply_type'],
      'supplier': {
        'name': inv['supplier_name'],
        'gstin': inv['supplier_gstin'],
        'state': inv['supplier_state'],
      },
      'receiver': {
        'name': inv['receiver_name'],
        'gstin': inv['receiver_gstin'],
        'state': inv['receiver_state'],
        'email': inv['receiver_email'],
      },
      'items': [
        for (final it in itemRows)
          {
            'id': it['id'],
            'description': it['description'],
            'sacCode': it['sac_code'],
            'quantity': it['quantity'],
            'unit': it['unit'],
            'amount': it['amount'],
            'discount': it['discount'],
            'gstRate': it['gst_rate'],
            'cessRate': it['cess_rate'],
          },
      ],
      'payments': [
        for (final p in payRows)
          {
            'id': p['id'],
            'date': _epochToIso(p['date'] as int),
            'amount': p['amount'],
            'tdsDeducted': p['tds_deducted'],
            'mode': p['method'],
            'notes': p['notes'],
          },
      ],
      'summary': {
        'taxableValue': _round2(totals['taxable']!),
        'totalTax': _round2(totals['tax']!),
        'grandTotal': _round2(totals['grandTotal']!),
        'cashPaid': _round2(paid['cashPaid']!),
        'tdsDeducted': _round2(paid['tdsDeducted']!),
        'balanceDue': _round2(
          (totals['grandTotal']! - paid['totalSettled']!).clamp(
            0.0,
            double.infinity,
          ),
        ),
      },
    };
  }

  Map<String, dynamic> _createDraftInvoice(final Map<String, dynamic> args) {
    final profileId = _requireString(args, 'profileId');
    final profileRows = db.select(
      'SELECT * FROM business_profiles WHERE id = ?',
      [profileId],
    );
    if (profileRows.isEmpty) {
      throw StateError('Business profile not found: $profileId');
    }
    final profile = profileRows.first;

    final rawItems = args['items'];
    if (rawItems is! List || rawItems.isEmpty) {
      throw ArgumentError('At least one line item in "items" is required');
    }

    final String? clientId = args['clientId'] as String?;
    Map<String, dynamic>? clientRow;
    if (clientId != null && clientId.isNotEmpty) {
      final cRows = db.select('SELECT * FROM clients WHERE id = ?', [clientId]);
      if (cRows.isNotEmpty) clientRow = cRows.first;
    }

    final receiverName =
        (args['receiverName'] as String?) ??
        (clientRow?['name'] as String?) ??
        '';
    if (receiverName.trim().isEmpty) {
      throw ArgumentError('receiverName (or valid clientId) is required');
    }

    final receiverGstin =
        (args['receiverGstin'] as String?) ??
        (clientRow?['gstin'] as String?) ??
        '';
    final receiverState =
        (args['receiverState'] as String?) ??
        (clientRow?['state'] as String?) ??
        '';
    final receiverAddress =
        (args['receiverAddress'] as String?) ??
        (clientRow?['address'] as String?) ??
        '';
    final receiverEmail =
        (args['receiverEmail'] as String?) ??
        (clientRow?['email'] as String?) ??
        '';
    final receiverPhone =
        (args['receiverPhone'] as String?) ??
        (clientRow?['phone'] as String?) ??
        '';

    final invoiceDate = args['invoiceDate'] != null
        ? DateTime.parse(args['invoiceDate'] as String)
        : DateTime.now();
    final dueDate = args['dueDate'] != null
        ? DateTime.parse(args['dueDate'] as String)
        : invoiceDate.add(const Duration(days: 15));

    final explicitNo = (args['invoiceNo'] as String?)?.trim();
    final series = (profile['invoice_series'] as String?) ?? 'INV-';
    final seq = (profile['invoice_sequence'] as int?) ?? 1;
    final invoiceNo = (explicitNo != null && explicitNo.isNotEmpty)
        ? explicitNo
        : '$series${seq.toString().padLeft(3, '0')}';

    final invoiceId = _uuid.v4();
    final placeOfSupply =
        (args['placeOfSupply'] as String?) ??
        (receiverState.isNotEmpty
            ? receiverState
            : (profile['state'] as String? ?? ''));

    db.execute('BEGIN');
    try {
      db.execute(
        'INSERT INTO invoices ('
        'id, profile_id, client_id, invoice_no, type, invoice_date, due_date, '
        'place_of_supply, style, reverse_charge, payment_terms, comments, '
        'bank_name, account_no, ifsc_code, branch, '
        'supplier_name, supplier_address, supplier_gstin, supplier_email, supplier_phone, supplier_state, '
        'receiver_name, receiver_address, receiver_gstin, receiver_state, receiver_email, receiver_phone, '
        'status, currency, supply_type'
        ') VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          invoiceId,
          profileId,
          clientId,
          invoiceNo,
          'invoice',
          invoiceDate.millisecondsSinceEpoch ~/ 1000,
          dueDate.millisecondsSinceEpoch ~/ 1000,
          placeOfSupply,
          'Modern',
          'N',
          (args['paymentTerms'] as String?) ??
              (profile['terms_and_conditions'] as String? ?? ''),
          (args['comments'] as String?) ??
              (profile['default_notes'] as String? ?? ''),
          profile['bank_name'] ?? '',
          profile['account_no'] ?? '',
          profile['ifsc_code'] ?? '',
          profile['branch'] ?? '',
          profile['company_name'] ?? '',
          profile['address'] ?? '',
          profile['gstin'] ?? '',
          profile['email'] ?? '',
          profile['phone'] ?? '',
          profile['state'] ?? '',
          receiverName.trim(),
          receiverAddress,
          receiverGstin,
          receiverState,
          receiverEmail,
          receiverPhone,
          'Draft',
          profile['currency_symbol'] == r'$' ? 'USD' : 'INR',
          'regular',
        ],
      );

      for (final raw in rawItems) {
        final item = (raw as Map).cast<String, dynamic>();
        final desc = _requireString(item, 'description');
        final amount = (item['amount'] as num?)?.toDouble() ?? 0.0;
        final qty = (item['quantity'] as num?)?.toDouble() ?? 1.0;
        final discount = (item['discount'] as num?)?.toDouble() ?? 0.0;
        final gstRate = (item['gstRate'] as num?)?.toDouble() ?? 18.0;
        final cessRate = (item['cessRate'] as num?)?.toDouble() ?? 0.0;
        final sacCode = (item['sacCode'] as String?) ?? '';
        final unit = (item['unit'] as String?) ?? 'Nos';

        db.execute(
          'INSERT INTO invoice_items (id, invoice_id, description, sac_code, code_type, year, amount, discount, quantity, unit, gst_rate, cess_rate) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
          [
            _uuid.v4(),
            invoiceId,
            desc,
            sacCode,
            'SAC',
            '',
            amount,
            discount,
            qty,
            unit,
            gstRate,
            cessRate,
          ],
        );
      }

      if (explicitNo == null || explicitNo.isEmpty) {
        db.execute(
          'UPDATE business_profiles SET invoice_sequence = ? WHERE id = ?',
          [seq + 1, profileId],
        );
      }

      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }

    final totals = _computeInvoiceTotals(invoiceId);
    return {
      'status': 'created',
      'invoiceId': invoiceId,
      'invoiceNo': invoiceNo,
      'state': 'Draft',
      'grandTotal': _round2(totals['grandTotal']!),
    };
  }

  Map<String, dynamic> _recordPayment(final Map<String, dynamic> args) {
    final invoiceId = _requireString(args, 'invoiceId');
    final invRows = db.select(
      'SELECT id, invoice_no FROM invoices WHERE id = ? AND deleted_at IS NULL',
      [invoiceId],
    );
    if (invRows.isEmpty) {
      throw StateError('Invoice not found: $invoiceId');
    }

    final amount = (args['amount'] as num?)?.toDouble() ?? 0.0;
    final tdsDeducted = (args['tdsDeducted'] as num?)?.toDouble() ?? 0.0;
    if (amount <= 0 && tdsDeducted <= 0) {
      throw ArgumentError('Either amount or tdsDeducted must be > 0');
    }

    final date = args['date'] != null
        ? DateTime.parse(args['date'] as String)
        : DateTime.now();
    final mode = (args['paymentMode'] as String?) ?? 'Bank Transfer';
    final notes = args['notes'] as String?;
    final paymentId = _uuid.v4();

    db.execute(
      'INSERT INTO payments (id, invoice_id, amount, date, method, notes, tds_deducted) '
      'VALUES (?, ?, ?, ?, ?, ?, ?)',
      [
        paymentId,
        invoiceId,
        amount < 0 ? 0.0 : amount,
        date.millisecondsSinceEpoch ~/ 1000,
        mode,
        notes,
        tdsDeducted < 0 ? 0.0 : tdsDeducted,
      ],
    );

    return {
      'status': 'recorded',
      'paymentId': paymentId,
      'invoiceId': invoiceId,
      'invoiceNo': invRows.first['invoice_no'],
      'amount': amount,
      'tdsDeducted': tdsDeducted,
    };
  }

  Map<String, dynamic> _getTdsSummary(final Map<String, dynamic> args) {
    final profileId = args['profileId'] as String?;
    final fyFilter = args['financialYear'] as String?;

    final where = <String>['i.deleted_at IS NULL', 'p.tds_deducted > 0'];
    final params = <Object?>[];
    if (profileId != null && profileId.isNotEmpty) {
      where.add('i.profile_id = ?');
      params.add(profileId);
    }

    final rows = db.select(
      'SELECT p.date, p.amount, p.tds_deducted, p.method, p.notes, '
      'i.id AS invoice_id, i.invoice_no, i.receiver_name, i.receiver_gstin '
      'FROM payments p JOIN invoices i ON p.invoice_id = i.id '
      'WHERE ${where.join(' AND ')} ORDER BY p.date DESC',
      params,
    );

    double totalTds = 0;
    double totalNet = 0;
    final byClient = <String, Map<String, dynamic>>{};

    for (final r in rows) {
      final dt = DateTime.fromMillisecondsSinceEpoch((r['date'] as int) * 1000);
      final fy = _fyLabel(dt);
      if (fyFilter != null &&
          fyFilter.isNotEmpty &&
          fyFilter != 'All' &&
          fy != fyFilter) {
        continue;
      }
      final tds = (r['tds_deducted'] as num).toDouble();
      final net = (r['amount'] as num).toDouble();
      totalTds += tds;
      totalNet += net;

      final clientName = (r['receiver_name'] as String?) ?? 'Unknown';
      final clientGstin = (r['receiver_gstin'] as String?) ?? '';
      final key = '$clientName|$clientGstin';

      final bucket = byClient.putIfAbsent(
        key,
        () => {
          'clientName': clientName,
          'clientGstin': clientGstin,
          'totalTdsDeducted': 0.0,
          'totalNetReceived': 0.0,
          'entries': <Map<String, dynamic>>[],
        },
      );
      bucket['totalTdsDeducted'] = _round2(
        (bucket['totalTdsDeducted'] as double) + tds,
      );
      bucket['totalNetReceived'] = _round2(
        (bucket['totalNetReceived'] as double) + net,
      );
      (bucket['entries'] as List).add({
        'invoiceNo': r['invoice_no'],
        'paymentDate': dt.toIso8601String().split('T').first,
        'tdsDeducted': _round2(tds),
        'netReceived': _round2(net),
      });
    }

    return {
      'financialYear': fyFilter ?? 'All',
      'totalTdsDeducted': _round2(totalTds),
      'totalNetReceived': _round2(totalNet),
      'clients': byClient.values.toList(),
    };
  }

  Map<String, dynamic> _getGstSummary(final Map<String, dynamic> args) {
    final profileId = args['profileId'] as String?;
    final fyFilter = args['financialYear'] as String?;

    final where = <String>['deleted_at IS NULL', "status != 'Cancelled'"];
    final params = <Object?>[];
    if (profileId != null && profileId.isNotEmpty) {
      where.add('profile_id = ?');
      params.add(profileId);
    }

    final rows = db.select(
      'SELECT id, invoice_date, discount_amount, supplier_state, place_of_supply, reverse_charge, supply_type '
      'FROM invoices WHERE ${where.join(' AND ')}',
      params,
    );

    double totalTaxable = 0;
    double totalCgst = 0;
    double totalSgst = 0;
    double totalIgst = 0;
    double totalCess = 0;
    int invoiceCount = 0;

    for (final r in rows) {
      final dt = DateTime.fromMillisecondsSinceEpoch(
        (r['invoice_date'] as int) * 1000,
      );
      if (fyFilter != null &&
          fyFilter.isNotEmpty &&
          fyFilter != 'All' &&
          _fyLabel(dt) != fyFilter) {
        continue;
      }
      invoiceCount++;
      final invId = r['id'] as String;
      final discountAmount = (r['discount_amount'] as num?)?.toDouble() ?? 0.0;
      final supplierState = (r['supplier_state'] as String? ?? '')
          .trim()
          .toLowerCase();
      final pos = (r['place_of_supply'] as String? ?? '').trim().toLowerCase();
      final supplyType = r['supply_type'] as String? ?? 'regular';
      final isInterState =
          supplyType != 'regular' ||
          (supplierState.isNotEmpty && pos.isNotEmpty && supplierState != pos);

      final itemRows = db.select(
        'SELECT amount, discount, quantity, gst_rate, cess_rate FROM invoice_items WHERE invoice_id = ?',
        [invId],
      );

      double rawNet = 0;
      final items = <Map<String, double>>[];
      for (final it in itemRows) {
        final net =
            ((it['amount'] as num).toDouble() *
                (it['quantity'] as num).toDouble()) -
            (it['discount'] as num).toDouble();
        rawNet += net;
        items.add({
          'net': net,
          'gstRate': (it['gst_rate'] as num).toDouble(),
          'cessRate': (it['cess_rate'] as num).toDouble(),
        });
      }

      for (final it in items) {
        final share = rawNet > 0 ? it['net']! / rawNet : 0.0;
        final taxable = (it['net']! - discountAmount * share).clamp(
          0.0,
          double.infinity,
        );
        totalTaxable += taxable;
        if (supplyType == 'exportWithLut' || supplyType == 'sezWithLut') {
          continue;
        }
        final gst = taxable * it['gstRate']! / 100.0;
        final cess = taxable * it['cessRate']! / 100.0;
        totalCess += cess;
        if (isInterState) {
          totalIgst += gst;
        } else {
          totalCgst += gst / 2.0;
          totalSgst += gst / 2.0;
        }
      }
    }

    return {
      'financialYear': fyFilter ?? 'All',
      'invoiceCount': invoiceCount,
      'totalTaxableValue': _round2(totalTaxable),
      'cgst': _round2(totalCgst),
      'sgst': _round2(totalSgst),
      'igst': _round2(totalIgst),
      'cess': _round2(totalCess),
      'totalGst': _round2(totalCgst + totalSgst + totalIgst + totalCess),
    };
  }

  // ── Helpers ──────────────────────────────────────────────────────────────

  Map<String, double> _computeInvoiceTotals(
    final String invoiceId, {
    final double discountAmount = 0.0,
  }) {
    final items = db.select(
      'SELECT amount, discount, quantity, gst_rate, cess_rate FROM invoice_items WHERE invoice_id = ?',
      [invoiceId],
    );
    double rawNet = 0;
    final parsed = <Map<String, double>>[];
    for (final it in items) {
      final net =
          ((it['amount'] as num).toDouble() *
              (it['quantity'] as num).toDouble()) -
          (it['discount'] as num).toDouble();
      rawNet += net;
      parsed.add({
        'net': net,
        'gstRate': (it['gst_rate'] as num).toDouble(),
        'cessRate': (it['cess_rate'] as num).toDouble(),
      });
    }
    double taxableSum = 0;
    double taxSum = 0;
    for (final it in parsed) {
      final share = rawNet > 0 ? it['net']! / rawNet : 0.0;
      final taxable = (it['net']! - discountAmount * share).clamp(
        0.0,
        double.infinity,
      );
      final tax = taxable * (it['gstRate']! + it['cessRate']!) / 100.0;
      taxableSum += taxable;
      taxSum += tax;
    }
    return {
      'taxable': taxableSum,
      'tax': taxSum,
      'grandTotal': taxableSum + taxSum,
    };
  }

  Map<String, double> _computeInvoicePayments(final String invoiceId) {
    final rows = db.select(
      'SELECT COALESCE(SUM(amount), 0) AS cash_paid, COALESCE(SUM(tds_deducted), 0) AS tds FROM payments WHERE invoice_id = ?',
      [invoiceId],
    );
    final cash = (rows.first['cash_paid'] as num).toDouble();
    final tds = (rows.first['tds'] as num).toDouble();
    return {'cashPaid': cash, 'tdsDeducted': tds, 'totalSettled': cash + tds};
  }

  String _requireString(final Map<String, dynamic> map, final String key) {
    final v = map[key];
    if (v is! String || v.trim().isEmpty) {
      throw ArgumentError('Missing required string parameter: $key');
    }
    return v.trim();
  }

  String _epochToIso(final int epochSeconds) =>
      DateTime.fromMillisecondsSinceEpoch(
        epochSeconds * 1000,
      ).toIso8601String().split('T').first;

  String _fyLabel(final DateTime dt) {
    final startYear = dt.month >= 4 ? dt.year : dt.year - 1;
    final endShort = (startYear + 1) % 100;
    return 'FY $startYear-${endShort.toString().padLeft(2, '0')}';
  }

  double _round2(final double v) => (v * 100).round() / 100.0;

  String _result(final dynamic id, final Map<String, dynamic> result) =>
      jsonEncode({'jsonrpc': '2.0', 'id': id, 'result': result});

  String _error(final dynamic id, final int code, final String message) =>
      jsonEncode({
        'jsonrpc': '2.0',
        'id': id,
        'error': {'code': code, 'message': message},
      });

  static const List<Map<String, dynamic>> _toolDefinitions = [
    {
      'name': 'list_profiles',
      'description': 'List all business profiles configured in InvoBharat.',
      'inputSchema': {'type': 'object', 'properties': {}},
    },
    {
      'name': 'list_clients',
      'description': 'List or search clients by name or GSTIN.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'profileId': {'type': 'string'},
          'query': {'type': 'string'},
          'limit': {'type': 'integer'},
        },
      },
    },
    {
      'name': 'upsert_client',
      'description': 'Create a new client or update an existing client.',
      'inputSchema': {
        'type': 'object',
        'required': ['profileId', 'name'],
        'properties': {
          'id': {'type': 'string'},
          'profileId': {'type': 'string'},
          'name': {'type': 'string'},
          'gstin': {'type': 'string'},
          'pan': {'type': 'string'},
          'address': {'type': 'string'},
          'state': {'type': 'string'},
          'stateCode': {'type': 'string'},
          'email': {'type': 'string'},
          'phone': {'type': 'string'},
          'notes': {'type': 'string'},
        },
      },
    },
    {
      'name': 'list_invoices',
      'description':
          'List invoices with computed totals, TDS, and balance due.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'profileId': {'type': 'string'},
          'status': {'type': 'string'},
          'clientName': {'type': 'string'},
          'limit': {'type': 'integer'},
        },
      },
    },
    {
      'name': 'get_invoice_details',
      'description':
          'Get full details, line items, and payments for an invoice.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'invoiceId': {'type': 'string'},
          'invoiceNo': {'type': 'string'},
        },
      },
    },
    {
      'name': 'create_draft_invoice',
      'description':
          'Create a new Draft invoice with line items in InvoBharat.',
      'inputSchema': {
        'type': 'object',
        'required': ['profileId', 'items'],
        'properties': {
          'profileId': {'type': 'string'},
          'clientId': {'type': 'string'},
          'receiverName': {'type': 'string'},
          'receiverGstin': {'type': 'string'},
          'receiverState': {'type': 'string'},
          'receiverAddress': {'type': 'string'},
          'receiverEmail': {'type': 'string'},
          'receiverPhone': {'type': 'string'},
          'placeOfSupply': {'type': 'string'},
          'invoiceNo': {'type': 'string'},
          'invoiceDate': {'type': 'string', 'description': 'ISO-8601 date'},
          'dueDate': {'type': 'string', 'description': 'ISO-8601 date'},
          'paymentTerms': {'type': 'string'},
          'comments': {'type': 'string'},
          'items': {
            'type': 'array',
            'items': {
              'type': 'object',
              'required': ['description', 'amount'],
              'properties': {
                'description': {'type': 'string'},
                'sacCode': {'type': 'string'},
                'quantity': {'type': 'number'},
                'unit': {'type': 'string'},
                'amount': {'type': 'number'},
                'discount': {'type': 'number'},
                'gstRate': {'type': 'number'},
                'cessRate': {'type': 'number'},
              },
            },
          },
        },
      },
    },
    {
      'name': 'record_payment',
      'description':
          'Record a payment and optional TDS deduction against an invoice.',
      'inputSchema': {
        'type': 'object',
        'required': ['invoiceId'],
        'properties': {
          'invoiceId': {'type': 'string'},
          'amount': {'type': 'number'},
          'tdsDeducted': {'type': 'number'},
          'date': {'type': 'string', 'description': 'ISO-8601 date'},
          'paymentMode': {'type': 'string'},
          'notes': {'type': 'string'},
        },
      },
    },
    {
      'name': 'get_tds_26as_summary',
      'description':
          'Get client-wise TDS deducted summary for Form 26AS reconciliation.',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'profileId': {'type': 'string'},
          'financialYear': {'type': 'string', 'description': 'e.g. FY 2026-27'},
        },
      },
    },
    {
      'name': 'get_gst_summary',
      'description':
          'Get GSTR output tax summary (taxable, CGST, SGST, IGST, Cess).',
      'inputSchema': {
        'type': 'object',
        'properties': {
          'profileId': {'type': 'string'},
          'financialYear': {'type': 'string', 'description': 'e.g. FY 2026-27'},
        },
      },
    },
  ];
}
