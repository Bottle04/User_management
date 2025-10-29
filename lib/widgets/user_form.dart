import 'dart:io'; // Cần thiết để làm việc với tệp (File)
import 'dart:convert'; // Cần thiết để xử lý JSON
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart'; // Vẫn dùng để chọn ảnh
import 'package:http/http.dart' as http; // Dùng để gọi API Cloudinary

// ************************************************************
// !!! VIỆC CỦA BẠN: HÃY THAY THẾ 2 DÒNG DƯỚI ĐÂY !!!
// (Xem Bước A trong hướng dẫn)
const String CLOUDINARY_CLOUD_NAME = 'dkn8mmvyw';
const String CLOUDINARY_UPLOAD_PRESET = 'flutter_app';
// ************************************************************

class UserForm extends StatefulWidget {
  final DocumentSnapshot? userDoc;

  const UserForm({Key? key, this.userDoc}) : super(key: key);

  @override
  _UserFormState createState() => _UserFormState();
}

class _UserFormState extends State<UserForm> {
  final _formKey = GlobalKey<FormState>();
  final _usersCollection = FirebaseFirestore.instance.collection('users');

  final _usernameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false;
  bool _isEditMode = false;

  File? _pickedImageFile; // Lưu tệp ảnh người dùng CHỌN
  String? _existingImageUrl; // Lưu URL ảnh cũ (nếu ở chế độ Sửa)

  @override
  void initState() {
    super.initState();
    if (widget.userDoc != null) {
      _isEditMode = true;
      final data = widget.userDoc!.data() as Map<String, dynamic>;

      _usernameController.text = data['username'] ?? '';
      _emailController.text = data['email'] ?? '';
      _passwordController.text = data['password'] ?? '';
      _existingImageUrl = data['image']; // Lưu URL ảnh cũ
    }
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // Hàm chọn ảnh (giữ nguyên)
  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    try {
      final XFile? pickedFile = await picker.pickImage(
        source: source,
        imageQuality: 50, // Nén ảnh
        maxWidth: 800,
      );

      if (pickedFile != null) {
        setState(() {
          _pickedImageFile = File(pickedFile.path); // Lưu tệp ảnh đã chọn
        });
      }
    } catch (e) {
      Fluttertoast.showToast(msg: "Lỗi khi chọn ảnh: $e");
    }
  }

  // === HÀM `_saveUser` ĐÃ CẬP NHẬT (Dùng Cloudinary) ===
  Future<void> _saveUser() async {
    final isValid = _formKey.currentState?.validate();
    if (isValid != true) {
      return;
    }

    // Kiểm tra xem người dùng đã điền thông tin Cloudinary chưa
    if (CLOUDINARY_CLOUD_NAME == 'YOUR_CLOUD_NAME_HERE' ||
        CLOUDINARY_UPLOAD_PRESET == 'YOUR_UPLOAD_PRESET_NAME_HERE') {
      Fluttertoast.showToast(
        msg:
            "Lỗi: Vui lòng cập nhật CLOUDINARY_CLOUD_NAME và CLOUDINARY_UPLOAD_PRESET trong file user_form.dart",
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      String imageUrlToSave =
          _existingImageUrl ?? ''; // Mặc định là ảnh cũ (hoặc rỗng)

      // 1. NẾU CÓ ẢNH MỚI, UPLOAD LÊN CLOUDINARY
      if (_pickedImageFile != null) {
        // Tạo URL API của Cloudinary
        final uri = Uri.parse(
            "https://api.cloudinary.com/v1_1/$CLOUDINARY_CLOUD_NAME/image/upload");

        // Tạo request
        final request = http.MultipartRequest('POST', uri)
          ..fields['upload_preset'] = CLOUDINARY_UPLOAD_PRESET
          ..files.add(await http.MultipartFile.fromPath(
              'file', _pickedImageFile!.path));

        Fluttertoast.showToast(msg: "Đang upload ảnh...");

        // Gửi request
        final response = await request.send();

        if (response.statusCode == 200) {
          // Lấy link ảnh an toàn (secure_url) từ kết quả
          final responseData = await response.stream.bytesToString();
          final jsonData = json.decode(responseData);
          imageUrlToSave = jsonData['secure_url'];
          Fluttertoast.showToast(msg: "Upload ảnh thành công!");
        } else {
          // Lỗi upload
          final errorData = await response.stream.bytesToString();
          Fluttertoast.showToast(
              msg: "Lỗi upload ảnh: ${response.statusCode}. $errorData",
              backgroundColor: Colors.red,
              toastLength: Toast.LENGTH_LONG);
          setState(() {
            _loading = false;
          });
          return;
        }
      }

      // 2. CHUẨN BỊ DỮ LIỆU ĐỂ LƯU VÀO FIRESTORE
      Map<String, dynamic> dataToSave = {
        'username': _usernameController.text.trim(),
        'email': _emailController.text.trim(),
        'image': imageUrlToSave, // Lưu URL ảnh (từ Cloudinary hoặc ảnh cũ)
      };

      if (_isEditMode) {
        // --- CẬP NHẬT (SỬA) ---
        final password = _passwordController.text.trim();
        if (password.isNotEmpty) {
          dataToSave['password'] = password; // Chỉ cập nhật pass nếu được nhập
        }

        await _usersCollection.doc(widget.userDoc!.id).update(dataToSave);
        Fluttertoast.showToast(
            msg: "Cập nhật thành công", backgroundColor: Colors.green);
      } else {
        // --- THÊM MỚI ---
        final password = _passwordController.text.trim();
        if (password.isEmpty) {
          Fluttertoast.showToast(
              msg: "Mật khẩu là bắt buộc khi thêm mới",
              backgroundColor: Colors.red);
          setState(() {
            _loading = false;
          });
          return;
        }
        dataToSave['password'] = password; // Thêm pass vào

        await _usersCollection.add(dataToSave);
        Fluttertoast.showToast(
            msg: "Thêm mới thành công", backgroundColor: Colors.green);
      }

      // Đóng BottomSheet sau khi lưu
      if (mounted) {
        Navigator.of(context).pop();
      }
    } catch (err) {
      Fluttertoast.showToast(
          msg: "Lỗi khi lưu: $err", backgroundColor: Colors.red);
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // Widget hiển thị chọn ảnh (giữ nguyên)
  Widget _buildImagePickerWidget() {
    ImageProvider? imageProvider;

    if (_pickedImageFile != null) {
      imageProvider = FileImage(_pickedImageFile!);
    } else if (_existingImageUrl != null && _existingImageUrl!.isNotEmpty) {
      imageProvider = NetworkImage(_existingImageUrl!);
    }

    return Column(
      children: [
        CircleAvatar(
          radius: 40,
          backgroundColor: Colors.grey[300],
          backgroundImage: imageProvider,
          child: (imageProvider == null)
              ? const Icon(Icons.person, size: 40, color: Colors.grey)
              : null,
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton.icon(
              icon: const Icon(Icons.camera_alt),
              label: const Text('Chụp ảnh'),
              onPressed: () => _pickImage(ImageSource.camera),
            ),
            const SizedBox(width: 10),
            TextButton.icon(
              icon: const Icon(Icons.image),
              label: const Text('Thư viện'),
              onPressed: () => _pickImage(ImageSource.gallery),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        top: 20,
        left: 20,
        right: 20,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          // Thêm SingleChildScrollView để cuộn
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _isEditMode ? 'Chỉnh Sửa Người Dùng' : 'Thêm Người Dùng Mới',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 24),
              _buildImagePickerWidget(),
              const SizedBox(height: 24),
              TextFormField(
                controller: _usernameController,
                decoration: const InputDecoration(labelText: 'Username *'),
                textCapitalization: TextCapitalization.words,
                validator: (value) => (value == null || value.isEmpty)
                    ? 'Không được để trống'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _emailController,
                decoration: const InputDecoration(labelText: 'Email *'),
                keyboardType: TextInputType.emailAddress,
                validator: (value) => (value == null || !value.contains('@'))
                    ? 'Email không hợp lệ'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: 'Password *',
                  hintText: _isEditMode ? 'Để trống nếu không đổi' : '',
                ),
                obscureText: true,
                validator: (value) =>
                    (!_isEditMode && (value == null || value.isEmpty))
                        ? 'Không được để trống'
                        : null,
              ),
              const SizedBox(height: 4),
              const Text(
                "CẢNH BÁO: Lưu mật khẩu dạng văn bản rõ ràng là RẤT NGUY HIỂM.",
                style: TextStyle(color: Colors.red, fontSize: 10),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              if (_loading) const CircularProgressIndicator(),
              if (!_loading)
                FilledButton(
                  onPressed: _saveUser,
                  child: Text(_isEditMode ? 'Cập Nhật' : 'Thêm Mới'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(double.infinity, 50),
                  ),
                ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
