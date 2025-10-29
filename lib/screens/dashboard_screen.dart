import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:admin_app/widgets/user_form.dart'; // Nhập form widget

class DashboardScreen extends StatefulWidget {
  // *** SỬA LỖI: Xóa 'adminUser' không cần thiết ***
  const DashboardScreen({Key? key}) : super(key: key);

  @override
  _DashboardScreenState createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // *** SỬA LỖI: Đổi tên collection thành 'users' cho nhất quán ***
  final _usersCollection = FirebaseFirestore.instance.collection('users');

  // Hàm hiển thị Form (Dialog) để Thêm / Sửa
  // DocumentSnapshot? userDoc:
  // - Nếu là null: Chế độ "Thêm mới"
  // - Nếu có giá trị: Chế độ "Sửa"
  void _showUserForm(DocumentSnapshot? userDoc) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Cho phép sheet cao hơn nửa màn hình
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          // Thêm padding để tránh bàn phím che lấp
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom,
            top: 20,
            left: 20,
            right: 20,
          ),
          // *** SỬA LỖI: Truyền 'userDoc' thay vì 'initialData' ***
          child: UserForm(userDoc: userDoc), // Sử dụng Widget UserForm
        );
      },
    );
  }

  // Hàm Xóa
  Future<void> _deleteUser(String docId) async {
    // Hiển thị dialog xác nhận trước khi xóa
    final bool? didConfirm = await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa'),
        content: const Text('Bạn có chắc chắn muốn xóa user này?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false), // Hủy
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true), // Xác nhận
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (didConfirm != true) {
      return; // Người dùng đã hủy
    }

    try {
      await _usersCollection.doc(docId).delete();
      Fluttertoast.showToast(msg: "Đã xóa người dùng", backgroundColor: Colors.green);
    } catch (err) {
      Fluttertoast.showToast(msg: "Lỗi khi xóa: $err", backgroundColor: Colors.red);
    }
  }

  // Widget để hiển thị ảnh (hoặc placeholder)
  Widget _buildUserAvatar(String imageUrl) {
    if (imageUrl.isEmpty || !imageUrl.startsWith('http')) {
      // Nếu không có ảnh hoặc link không hợp lệ
      return const CircleAvatar(
        radius: 25,
        backgroundColor: Colors.black12,
        child: Icon(Icons.person, color: Colors.white, size: 30),
      );
    }
    
    // Nếu có ảnh, sử dụng Image.network với xử lý lỗi
    return CircleAvatar(
      radius: 25,
      backgroundImage: NetworkImage(imageUrl),
      onBackgroundImageError: (exception, stackTrace) {
        // Xử lý nếu link ảnh bị lỗi
        print("Lỗi tải ảnh: $exception");
      },
      child: null, // Đặt là null khi có backgroundImage
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bảng Điều Khiển Admin'),
        actions: [
          // Nút Đăng xuất
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              // AuthWrapper (trong main.dart) sẽ tự động điều hướng về màn hình Login
            },
            tooltip: 'Đăng xuất',
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        // Lắng nghe thay đổi trên collection
        stream: _usersCollection.snapshots(),
        builder: (context, snapshot) {
          // Trạng thái đang tải
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          // Báo lỗi
          if (snapshot.hasError) {
            return const Center(child: Text('Đã xảy ra lỗi khi tải dữ liệu.'));
          }
          // Không có dữ liệu
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('Chưa có người dùng nào. Bấm + để thêm.'));
          }

          // Lấy danh sách tài liệu
          final userDocs = snapshot.data!.docs;

          // Hiển thị danh sách
          return ListView.builder(
            padding: const EdgeInsets.all(8.0),
            itemCount: userDocs.length,
            itemBuilder: (context, index) {
              final doc = userDocs[index];
              final data = doc.data() as Map<String, dynamic>;
              
              final String imageUrl = data.containsKey('image') ? data['image'] : '';
              final String username = data.containsKey('username') ? data['username'] : 'N/A';
              final String email = data.containsKey('email') ? data['email'] : 'N/A';
              final String password = data.containsKey('password') ? data['password'] : 'N/A';

              return Card(
                elevation: 3,
                margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                  leading: _buildUserAvatar(imageUrl),
                  title: Text(username, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(email),
                      const SizedBox(height: 4),
                      // Hiển thị mật khẩu theo yêu cầu (RẤT NGUY HIỂM)
                      Text(
                        'Pass: $password',
                        style: const TextStyle(
                          color: Colors.red,
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Nút Sửa
                      IconButton(
                        icon: const Icon(Icons.edit, color: Colors.blueAccent),
                        onPressed: () => _showUserForm(doc), 
                        tooltip: 'Sửa',
                      ),
                      // Nút Xóa
                      IconButton(
                        icon: const Icon(Icons.delete, color: Colors.redAccent),
                        onPressed: () => _deleteUser(doc.id), 
                        tooltip: 'Xóa',
                      ),
                    ],
                  ),
                  isThreeLine: true,
                ),
              );
            },
          );
        },
      ),
      // Nút Thêm Mới
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showUserForm(null), // null = Thêm mới
        child: const Icon(Icons.add),
        tooltip: 'Thêm Người Dùng Mới',
        backgroundColor: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}

