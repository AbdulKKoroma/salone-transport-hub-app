import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;
import '../../core/session.dart';
import '../../models/models.dart';
import '../../services/phone_service.dart';

class EditContact extends StatefulWidget {
  const EditContact({super.key, required this.user});
  final AppUser user;
  @override
  State<EditContact> createState() => _EditContactState();
}

class _EditContactState extends State<EditContact> {
  final form = GlobalKey<FormState>();
  late final name = TextEditingController(text: widget.user.name);
  late final phone = TextEditingController(text: widget.user.phone);
  late final handle = TextEditingController(text: widget.user.username);
  bool busy = false;
  String? error;
  @override
  void dispose() {
    name.dispose();
    phone.dispose();
    handle.dispose();
    super.dispose();
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final client = Session.auth.client;
      final id = client.auth.currentUser!.id;
      await client
          .from('profiles')
          .update({
            'full_name': name.text.trim(),
            'username': handle.text.trim().toLowerCase(),
            'phone': PhoneService.parse(phone.text).e164
          })
          .eq('id', id)
          .select('id')
          .single();
      final updated = await Session.auth.restore();
      if (updated != null && client.auth.currentUser?.id == id) {
        Session.afterLogin(updated);
      }
      if (mounted) Navigator.pop(context, true);
    } on PostgrestException catch (e) {
      error = e.code == '23505'
          ? 'That username is already in use.'
          : 'Could not save your details. Check your entries and retry.';
    } catch (_) {
      error = 'Please refresh your profile and check your connection.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      appBar: AppBar(title: const Text('Edit profile')),
      body: SafeArea(
          child: Form(
              key: form,
              child: ListView(padding: const EdgeInsets.all(20), children: [
                TextFormField(
                    controller: name,
                    maxLength: 100,
                    decoration: const InputDecoration(labelText: 'Full name'),
                    validator: (v) => (v ?? '').trim().length < 2
                        ? 'Enter at least two characters.'
                        : null),
                TextFormField(
                    controller: handle,
                    maxLength: 30,
                    decoration: const InputDecoration(labelText: 'Username'),
                    validator: (v) => RegExp(r'^[a-z0-9_]{3,30}$')
                            .hasMatch((v ?? '').trim().toLowerCase())
                        ? null
                        : 'Use 3–30 letters, numbers or underscores.'),
                TextFormField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration:
                        const InputDecoration(labelText: 'Contact phone'),
                    validator: PhoneService.validate),
                if (error != null) Text(error!),
                FilledButton(
                    onPressed: busy ? null : save,
                    child: Text(busy ? 'Saving…' : 'Save changes'))
              ]))));
}
