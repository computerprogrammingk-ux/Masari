import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/database/masari_database.dart';

// ======================================================
// EXPENSE MODEL
// ======================================================

class _ExpenseRecord {
  final String id;
  final String tripId;
  final String title;
  final double amount;
  final String note;
  final DateTime date;

  const _ExpenseRecord({
    required this.id,
    required this.tripId,
    required this.title,
    required this.amount,
    required this.note,
    required this.date,
  });

  factory _ExpenseRecord.fromMap(Map<String, Object?> map) {
    final rawAmount = map['amount'];

    final rawDate = map['date'];

    DateTime parsedDate;

    if (rawDate is int) {
      parsedDate = DateTime.fromMillisecondsSinceEpoch(rawDate);
    } else {
      parsedDate =
          DateTime.tryParse(rawDate?.toString() ?? '') ?? DateTime.now();
    }

    return _ExpenseRecord(
      id: map['id'].toString(),
      tripId: map['tripId'].toString(),
      title: map['title'].toString(),
      amount: rawAmount is num
          ? rawAmount.toDouble()
          : double.tryParse(rawAmount.toString()) ?? 0,
      note: map['note']?.toString() ?? '',
      date: parsedDate,
    );
  }

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'tripId': tripId,
      'title': title,
      'amount': amount,
      'note': note,
      'date': date.toIso8601String(),
    };
  }
}

// ======================================================
// EXPENSES SCREEN
// ======================================================

class ExpensesScreen extends StatefulWidget {
  final String tripId;
  final String tripName;

  const ExpensesScreen({
    super.key,
    required this.tripId,
    required this.tripName,
  });

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  List<_ExpenseRecord> _expenses = [];

  bool _isLoading = true;
  bool _loadError = false;
  bool _isSaving = false;

  double get _total {
    return _expenses.fold(0.0, (sum, expense) => sum + expense.amount);
  }

  final SupabaseClient _client = Supabase.instance.client;

  // ====================================================
  // LOCAL SYNC QUEUE
  // ====================================================

  Future<void> _ensureSyncQueue(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS expense_sync_queue (
        id TEXT NOT NULL,
        tripId TEXT NOT NULL,
        userId TEXT NOT NULL,
        operation TEXT NOT NULL,
        payload TEXT,
        PRIMARY KEY (id, userId)
      )
    ''');
  }

  Future<void> _queueExpenseChange(
    DatabaseExecutor executor, {
    required _ExpenseRecord expense,
    required String userId,
    required String operation,
  }) async {
    await executor.insert('expense_sync_queue', {
      'id': expense.id,
      'tripId': widget.tripId,
      'userId': userId,
      'operation': operation,
      'payload': operation == 'upsert'
          ? jsonEncode(_toCloudMap(expense))
          : null,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ====================================================
  // CLOUD DATA MAPPING
  // ====================================================

  Map<String, dynamic> _toCloudMap(_ExpenseRecord expense) {
    return {
      'id': expense.id,
      'trip_id': expense.tripId.isEmpty ? widget.tripId : expense.tripId,
      'title': expense.title,
      'amount': expense.amount,
      'note': expense.note,
      'date': expense.date.toIso8601String(),
    };
  }

  _ExpenseRecord _fromCloudMap(Map<String, dynamic> map) {
    return _ExpenseRecord(
      id: map['id'] as String,
      tripId: map['trip_id'] as String,
      title: map['title'] as String? ?? '',
      amount: (map['amount'] as num?)?.toDouble() ?? 0,
      note: map['note'] as String? ?? '',
      date: DateTime.tryParse(map['date']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  Map<String, Object?> _toLocalMap(_ExpenseRecord expense) {
    return {
      ...expense.toMap(),
      'tripId': expense.tripId.isEmpty ? widget.tripId : expense.tripId,
    };
  }

  Future<List<Map<String, dynamic>>> _fetchCloudExpenses() async {
    final response = await _client
        .from('expenses')
        .select()
        .eq('trip_id', widget.tripId)
        .order('date', ascending: false);

    return List<Map<String, dynamic>>.from(response);
  }

  // ====================================================
  // SEND PENDING OPERATIONS TO SUPABASE
  // ====================================================

  Future<void> _flushPendingExpenseChanges(Database db, String userId) async {
    final pendingRows = await db.query(
      'expense_sync_queue',
      where: 'tripId = ? AND userId = ?',
      whereArgs: [widget.tripId, userId],
      orderBy: 'rowid ASC',
    );

    for (final row in pendingRows) {
      final expenseId = row['id'] as String;
      final operation = row['operation'] as String;

      if (operation == 'upsert') {
        final payloadText = row['payload'] as String?;
        if (payloadText == null) {
          throw StateError('بيانات المصروف المعلّق غير موجودة: $expenseId');
        }

        final payload = jsonDecode(payloadText) as Map<String, dynamic>;
        await _client.from('expenses').upsert(payload, onConflict: 'id');
      } else if (operation == 'delete') {
        await _client
            .from('expenses')
            .delete()
            .eq('id', expenseId)
            .eq('trip_id', widget.tripId);
      } else {
        throw StateError('عملية مزامنة مصروف غير معروفة: $operation');
      }

      await db.delete(
        'expense_sync_queue',
        where: 'id = ? AND userId = ?',
        whereArgs: [expenseId, userId],
      );

      debugPrint('MASARI CLOUD: Expense $operation completed ($expenseId)');
    }
  }

  // ====================================================
  // SYNCHRONIZE LOCAL AND CLOUD EXPENSES
  // ====================================================

  Future<void> _syncExpensesWithCloud(Database db, String userId) async {
    await _flushPendingExpenseChanges(db, userId);

    var cloudRows = await _fetchCloudExpenses();
    final cloudIds = cloudRows.map((row) => row['id'] as String).toSet();

    // Preserve existing local expenses and upload local records that
    // have not yet been copied to this trip's cloud records.
    final localRows = await db.query(
      'expenses',
      where: 'tripId = ?',
      whereArgs: [widget.tripId],
    );

    await db.transaction((transaction) async {
      for (final row in localRows) {
        final expense = _ExpenseRecord.fromMap(row);
        if (!cloudIds.contains(expense.id)) {
          await _queueExpenseChange(
            transaction,
            expense: expense,
            userId: userId,
            operation: 'upsert',
          );
        }
      }
    });

    await _flushPendingExpenseChanges(db, userId);
    cloudRows = await _fetchCloudExpenses();

    // Download cloud records to SQLite without clearing local data.
    await db.transaction((transaction) async {
      for (final row in cloudRows) {
        final expense = _fromCloudMap(row);
        await transaction.insert(
          'expenses',
          _toLocalMap(expense),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });

    debugPrint('MASARI CLOUD: Loaded ${cloudRows.length} expenses');
  }

  // ====================================================
  // INITIALIZATION
  // ====================================================

  @override
  void initState() {
    super.initState();
    _loadExpenses();
  }

  // ====================================================
  // LOAD EXPENSES FROM SQLITE
  // ====================================================

  Future<void> _loadExpenses() async {
    try {
      final db = await MasariDatabase.instance.database;
      await _ensureSyncQueue(db);

      // Load local data first so the screen remains usable offline.
      var rows = await db.query(
        'expenses',
        where: 'tripId = ?',
        whereArgs: [widget.tripId],
        orderBy: 'date DESC',
      );

      if (!mounted) return;

      setState(() {
        _expenses = rows.map((row) => _ExpenseRecord.fromMap(row)).toList();
        _isLoading = false;
        _loadError = false;
      });

      final userId = _client.auth.currentUser?.id;
      if (userId == null) {
        debugPrint('MASARI CLOUD: No signed-in user; expenses remain local');
        return;
      }

      try {
        await _syncExpensesWithCloud(db, userId);

        rows = await db.query(
          'expenses',
          where: 'tripId = ?',
          whereArgs: [widget.tripId],
          orderBy: 'date DESC',
        );

        if (!mounted) return;

        setState(() {
          _expenses = rows.map((row) => _ExpenseRecord.fromMap(row)).toList();
        });
      } catch (cloudError, cloudStackTrace) {
        debugPrint('EXPENSE CLOUD SYNC ERROR: $cloudError');
        debugPrintStack(stackTrace: cloudStackTrace);
        // Keep the local list visible. Pending operations remain queued.
      }

      debugPrint('MASARI DATABASE: Expenses loaded (${_expenses.length})');
    } catch (error, stackTrace) {
      debugPrint('EXPENSES LOAD ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = true;
      });
    }
  }

  // ====================================================
  // RETRY LOADING
  // ====================================================

  Future<void> _retryLoading() async {
    setState(() {
      _isLoading = true;
      _loadError = false;
    });

    await _loadExpenses();
  }

  // ====================================================
  // ADD EXPENSE
  // ====================================================

  Future<void> _addExpense() async {
    if (_isLoading || _loadError || _isSaving) return;

    final expense = await showDialog<_ExpenseRecord>(
      context: context,
      builder: (_) => const _AddExpenseDialog(),
    );

    if (!mounted || expense == null) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final db = await MasariDatabase.instance.database;
      await _ensureSyncQueue(db);
      final userId = _client.auth.currentUser?.id;

      await db.transaction((transaction) async {
        await transaction.insert(
          'expenses',
          _toLocalMap(
            _ExpenseRecord(
              id: expense.id,
              tripId: widget.tripId,
              title: expense.title,
              amount: expense.amount,
              note: expense.note,
              date: expense.date,
            ),
          ),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );

        if (userId != null) {
          await _queueExpenseChange(
            transaction,
            expense: expense,
            userId: userId,
            operation: 'upsert',
          );
        }
      });

      bool cloudSynced = false;
      if (userId != null) {
        try {
          await _flushPendingExpenseChanges(db, userId);
          cloudSynced = true;
        } catch (cloudError, cloudStackTrace) {
          debugPrint('EXPENSE CLOUD SAVE ERROR: $cloudError');
          debugPrintStack(stackTrace: cloudStackTrace);
        }
      }

      if (!mounted) return;

      setState(() {
        _expenses.removeWhere((item) => item.id == expense.id);
        _expenses.insert(
          0,
          _ExpenseRecord(
            id: expense.id,
            tripId: widget.tripId,
            title: expense.title,
            amount: expense.amount,
            note: expense.note,
            date: expense.date,
          ),
        );
        _isSaving = false;
      });

      debugPrint('MASARI DATABASE: Expense saved');
      _showMessage(
        cloudSynced
            ? 'تمت إضافة المصروف ومزامنته مع السحابة'
            : 'تم حفظ المصروف على الهاتف، وستتم مزامنته عند توفر الاتصال',
      );
    } catch (error, stackTrace) {
      debugPrint('EXPENSE SAVE ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showMessage('تعذر حفظ المصروف');
    }
  }

  // ====================================================
  // EDIT EXPENSE
  // ====================================================

  Future<void> _editExpense(_ExpenseRecord currentExpense) async {
    if (_isSaving) return;

    final updatedExpense = await showDialog<_ExpenseRecord>(
      context: context,
      builder: (_) => _AddExpenseDialog(initialExpense: currentExpense),
    );

    if (!mounted || updatedExpense == null) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final db = await MasariDatabase.instance.database;
      await _ensureSyncQueue(db);
      final userId = _client.auth.currentUser?.id;

      final expenseToSave = _ExpenseRecord(
        id: currentExpense.id,
        tripId: widget.tripId,
        title: updatedExpense.title,
        amount: updatedExpense.amount,
        note: updatedExpense.note,
        date: currentExpense.date,
      );

      final changedCount = await db.transaction<int>((transaction) async {
        final count = await transaction.update(
          'expenses',
          _toLocalMap(expenseToSave),
          where: 'id = ? AND tripId = ?',
          whereArgs: [currentExpense.id, widget.tripId],
        );

        if (count > 0 && userId != null) {
          await _queueExpenseChange(
            transaction,
            expense: expenseToSave,
            userId: userId,
            operation: 'upsert',
          );
        }

        return count;
      });

      if (changedCount == 0) {
        if (!mounted) return;
        setState(() => _isSaving = false);
        _showMessage('تعذر العثور على المصروف');
        return;
      }

      bool cloudSynced = false;
      if (userId != null) {
        try {
          await _flushPendingExpenseChanges(db, userId);
          cloudSynced = true;
        } catch (cloudError, cloudStackTrace) {
          debugPrint('EXPENSE CLOUD UPDATE ERROR: $cloudError');
          debugPrintStack(stackTrace: cloudStackTrace);
        }
      }

      if (!mounted) return;

      setState(() {
        final index = _expenses.indexWhere(
          (item) => item.id == currentExpense.id,
        );
        if (index >= 0) {
          _expenses[index] = expenseToSave;
        }
        _isSaving = false;
      });

      _showMessage(
        cloudSynced
            ? 'تم تعديل المصروف ومزامنته مع السحابة'
            : 'تم تعديل المصروف على الهاتف، وستتم مزامنته لاحقًا',
      );
    } catch (error, stackTrace) {
      debugPrint('EXPENSE UPDATE ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() => _isSaving = false);
      _showMessage('تعذر تعديل المصروف');
    }
  }

  // ====================================================
  // DELETE EXPENSE
  // ====================================================

  Future<void> _deleteExpense(_ExpenseRecord expense) async {
    if (_isSaving) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('حذف المصروف'),
          content: Text('هل تريد حذف المصروف "${expense.title}"؟'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('إلغاء'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('حذف', style: TextStyle(color: Colors.red)),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final db = await MasariDatabase.instance.database;
      await _ensureSyncQueue(db);
      final userId = _client.auth.currentUser?.id;

      final deletedCount = await db.transaction<int>((transaction) async {
        if (userId != null) {
          await _queueExpenseChange(
            transaction,
            expense: expense,
            userId: userId,
            operation: 'delete',
          );
        }

        return transaction.delete(
          'expenses',
          where: 'id = ? AND tripId = ?',
          whereArgs: [expense.id, widget.tripId],
        );
      });

      bool cloudSynced = false;
      if (deletedCount > 0 && userId != null) {
        try {
          await _flushPendingExpenseChanges(db, userId);
          cloudSynced = true;
        } catch (cloudError, cloudStackTrace) {
          debugPrint('EXPENSE CLOUD DELETE ERROR: $cloudError');
          debugPrintStack(stackTrace: cloudStackTrace);
        }
      }

      if (!mounted) return;

      setState(() {
        if (deletedCount > 0) {
          _expenses.removeWhere((item) => item.id == expense.id);
        }
        _isSaving = false;
      });

      if (deletedCount == 0) {
        _showMessage('تعذر العثور على المصروف');
      } else {
        _showMessage(
          cloudSynced
              ? 'تم حذف المصروف ومزامنة الحذف'
              : 'تم حذف المصروف من الهاتف، وستتم مزامنة الحذف لاحقًا',
        );
      }
    } catch (error, stackTrace) {
      debugPrint('EXPENSE DELETE ERROR: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showMessage('تعذر حذف المصروف');
    }
  }

  // ====================================================
  // SHOW MESSAGE
  // ====================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  // ====================================================
  // DATE FORMAT
  // ====================================================

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  // ====================================================
  // EMPTY STATE
  // ====================================================

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 65,
              color: Colors.grey.shade400,
            ),

            const SizedBox(height: 12),

            const Text(
              'لا توجد مصروفات حتى الآن',
              style: TextStyle(color: Colors.grey, fontSize: 15),
            ),

            const SizedBox(height: 12),

            ElevatedButton.icon(
              onPressed: _addExpense,
              icon: const Icon(Icons.add),
              label: const Text('إضافة أول مصروف'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ====================================================
  // EXPENSE CARD
  // ====================================================

  Widget _buildExpenseCard(_ExpenseRecord expense) {
    return Card(
      color: AppColors.white,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
          child: const Icon(Icons.receipt, color: AppColors.primary),
        ),
        title: Text(
          expense.title,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.dark,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_formatDate(expense.date)),
            if (expense.note.isNotEmpty) Text(expense.note),
          ],
        ),
        trailing: SizedBox(
          width: 142,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    expense.amount.toStringAsFixed(2),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'تعديل المصروف',
                visualDensity: VisualDensity.compact,
                onPressed: _isSaving ? null : () => _editExpense(expense),
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: AppColors.primary,
                ),
              ),
              IconButton(
                tooltip: 'حذف المصروف',
                visualDensity: VisualDensity.compact,
                onPressed: _isSaving ? null : () => _deleteExpense(expense),
                icon: const Icon(
                  Icons.delete_outline,
                  size: 19,
                  color: Colors.red,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ====================================================
  // ERROR STATE
  // ====================================================

  Widget _buildLoadError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 55),

            const SizedBox(height: 12),

            const Text(
              'تعذر تحميل المصروفات',
              style: TextStyle(
                color: AppColors.dark,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            const Text(
              'تحقق من قاعدة البيانات وحاول مرة أخرى.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.grey),
            ),

            const SizedBox(height: 15),

            ElevatedButton.icon(
              onPressed: _retryLoading,
              icon: const Icon(Icons.refresh),
              label: const Text('إعادة المحاولة'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ====================================================
  // MAIN UI
  // ====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      appBar: AppBar(
        title: const Text('المصروفات'),
        centerTitle: true,
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.dark,
      ),

      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _loadError
          ? _buildLoadError()
          : Column(
              children: [
                // Total expenses card.
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: AppColors.primary,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.account_balance_wallet_outlined,
                        color: Colors.white,
                        size: 32,
                      ),

                      const SizedBox(height: 10),

                      const Text(
                        'إجمالي المصروفات',
                        style: TextStyle(color: Colors.white70, fontSize: 15),
                      ),

                      const SizedBox(height: 8),

                      Text(
                        _total.toStringAsFixed(2),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 30,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        '${_expenses.length} مصروف',
                        style: const TextStyle(color: Colors.white70),
                      ),

                      const SizedBox(height: 5),

                      Text(
                        widget.tripName,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                // Expenses list title.
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'قائمة المصروفات',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.dark,
                        ),
                      ),

                      TextButton.icon(
                        onPressed: _isSaving ? null : _addExpense,
                        icon: const Icon(Icons.add),
                        label: const Text('إضافة'),
                      ),
                    ],
                  ),
                ),

                // Expenses list.
                Expanded(
                  child: _expenses.isEmpty
                      ? _buildEmptyState()
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          itemCount: _expenses.length,
                          itemBuilder: (context, index) {
                            return _buildExpenseCard(_expenses[index]);
                          },
                        ),
                ),

                if (_isSaving)
                  const LinearProgressIndicator(color: AppColors.primary),
              ],
            ),

      floatingActionButton: _isLoading || _loadError || _isSaving
          ? null
          : FloatingActionButton.extended(
              onPressed: _addExpense,
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('إضافة مصروف'),
            ),
    );
  }
}

// ======================================================
// ADD EXPENSE DIALOG
// ======================================================

class _AddExpenseDialog extends StatefulWidget {
  final _ExpenseRecord? initialExpense;

  const _AddExpenseDialog({this.initialExpense});
  @override
  State<_AddExpenseDialog> createState() => _AddExpenseDialogState();
}

class _AddExpenseDialogState extends State<_AddExpenseDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();

    final expense = widget.initialExpense;
    _titleController = TextEditingController(text: expense?.title ?? '');
    _amountController = TextEditingController(
      text: expense == null ? '' : expense.amount.toString(),
    );
    _noteController = TextEditingController(text: expense?.note ?? '');
  }

  // ====================================================
  // SUBMIT
  // ====================================================

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final title = _titleController.text.trim();

    final amount = double.parse(
      _amountController.text.trim().replaceAll(',', '.'),
    );

    final expense = _ExpenseRecord(
      id:
          widget.initialExpense?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      tripId: widget.initialExpense?.tripId ?? '',
      title: title,
      amount: amount,
      note: _noteController.text.trim(),
      date: DateTime.now(),
    );

    Navigator.of(context).pop(expense);
  }

  // ====================================================
  // DISPOSE
  // ====================================================

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();

    super.dispose();
  }

  // ====================================================
  // BUILD
  // ====================================================

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(
        widget.initialExpense == null ? 'إضافة مصروف جديد' : 'تعديل المصروف',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.dark, fontWeight: FontWeight.bold),
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _titleController,
                textDirection: TextDirection.rtl,
                decoration: const InputDecoration(
                  labelText: 'اسم المصروف',
                  prefixIcon: Icon(Icons.receipt_long),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'أدخل اسم المصروف';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 12),

              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'المبلغ',
                  prefixIcon: Icon(Icons.payments_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final amount = double.tryParse(
                    (value ?? '').trim().replaceAll(',', '.'),
                  );

                  if (amount == null || amount <= 0) {
                    return 'أدخل مبلغًا صحيحًا';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 12),

              TextFormField(
                controller: _noteController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة (اختياري)',
                  prefixIcon: Icon(Icons.notes),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء', style: TextStyle(color: AppColors.grey)),
        ),

        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
          ),
          child: Text(
            widget.initialExpense == null ? 'إضافة' : 'حفظ التعديلات',
          ),
        ),
      ],
    );
  }
}
