import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../models/table_model.dart';

class EditTableScreen extends StatefulWidget {
  final TableModel table;

  const EditTableScreen({super.key, required this.table});

  @override
  State<EditTableScreen> createState() => _EditTableScreenState();
}

class _EditTableScreenState extends State<EditTableScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _tableNumberController;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _tableNumberController =
        TextEditingController(text: widget.table.tableNumber);
  }

  @override
  void dispose() {
    _tableNumberController.dispose();
    super.dispose();
  }

  Future<void> _updateTable() async {
    if (_formKey.currentState!.validate()) {
      setState(() {
        _isLoading = true;
      });

      try {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        final user = authProvider.user;

        if (user?.restaurantId == null) {
          throw Exception('กรุณาตั้งค่าร้านก่อน');
        }

        final updatedTable = TableModel(
          id: widget.table.id,
          restaurantId: widget.table.restaurantId,
          tableNumber: _tableNumberController.text.trim(),
          qrCodeData: widget.table.qrCodeData,
          menuIds: widget.table.menuIds,
          createdAt: widget.table.createdAt,
        );

        await DatabaseService().updateTable(updatedTable);

        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('อัปเดตโต๊ะสำเร็จ')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(e.toString().replaceAll('Exception: ', '')),
            ),
          );
        }
      } finally {
        if (mounted) {
          setState(() {
            _isLoading = false;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('แก้ไขโต๊ะ'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.table_restaurant,
                size: 80,
                color: Colors.deepOrange,
              ),
              const SizedBox(height: 24),
              TextFormField(
                controller: _tableNumberController,
                decoration: const InputDecoration(
                  labelText: 'ชื่อโต๊ะ *',
                  prefixIcon: Icon(Icons.table_restaurant),
                  border: OutlineInputBorder(),
                  helperText: 'เช่น โต๊ะ 1, โต๊ะ A, VIP 1',
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'กรุณากรอกชื่อโต๊ะ';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),
              Card(
                color: Colors.blue[50],
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info_outline, color: Colors.blue[700]),
                          const SizedBox(width: 8),
                          Text(
                            'ข้อมูลเพิ่มเติม',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue[700],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'QR Code: ${widget.table.qrCodeData}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'จำนวนเมนู: ${widget.table.menuIds.length} รายการ',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _isLoading ? null : _updateTable,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  backgroundColor: Colors.deepOrange,
                  foregroundColor: Colors.white,
                ),
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text(
                        'บันทึกการแก้ไข',
                        style: TextStyle(fontSize: 16),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

