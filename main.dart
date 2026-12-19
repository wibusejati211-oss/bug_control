import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(useMaterial3: true),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final codeCtrl = TextEditingController(text: '123456');
  final msgCtrl = TextEditingController(text: 'Halo!');
  String mode = '';
  String status = 'Belum tersambung';
  StreamSubscription<String>? sub;

  String get topic => 'bugcontrol-${codeCtrl.text.trim()}';

  Future<void> send(String command) async {
    setState(() => status = 'Mengirim...');
    try {
      final client = HttpClient();
      final req = await client.postUrl(Uri.parse('https://ntfy.sh/$topic'));
      req.write(command);
      final res = await req.close();
      await res.drain();
      client.close();
      setState(() => status = 'Terkirim: $command');
    } catch (e) {
      setState(() => status = 'Gagal kirim, cek internet');
    }
  }

  Future<void> listen() async {
    await sub?.cancel();
    setState(() => status = 'Menunggu perintah... jangan tutup aplikasi');
    try {
      final client = HttpClient();
      final req = await client.getUrl(Uri.parse('https://ntfy.sh/$topic/json'));
      final res = await req.close();
      sub = res.transform(utf8.decoder).transform(const LineSplitter()).listen((line) async {
        if (line.trim().isEmpty) return;
        final data = jsonDecode(line);
        if (data['event'] != 'message') return;
        final command = data['message'].toString();
        if (command == 'VIBRATE') {
          for (int i = 0; i < 5; i++) {
            HapticFeedback.vibrate();
            await Future.delayed(const Duration(milliseconds: 400));
          }
          setState(() => status = 'Dapat perintah: GETAR');
        } else if (command.startsWith('MSG:')) {
          final text = command.substring(4);
          setState(() => status = 'Dapat pesan: $text');
          if (mounted) {
            showDialog(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('Pesan dari temanmu'),
                content: Text(text, style: const TextStyle(fontSize: 24)),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
                ],
              ),
            );
          }
        }
      });
    } catch (e) {
      setState(() => status = 'Gagal tersambung, cek internet');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bug Control Panel')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Kode pasangan (harus sama berdua)'),
            TextField(controller: codeCtrl, keyboardType: TextInputType.number, style: const TextStyle(fontSize: 24)),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: ElevatedButton(onPressed: () => setState(() => mode = 'control'), child: const Text('Saya Pengontrol'))),
                const SizedBox(width: 10),
                Expanded(child: ElevatedButton(onPressed: () => setState(() => mode = 'target'), child: const Text('Saya HP Target'))),
              ],
            ),
            const SizedBox(height: 20),
            Text(status),
            const SizedBox(height: 20),
            if (mode == 'control') ...[
              ElevatedButton(onPressed: () => send('VIBRATE'), child: const Text('GETARKAN HP TEMAN')),
              const SizedBox(height: 16),
              TextField(controller: msgCtrl, decoration: const InputDecoration(labelText: 'Isi pesan')),
              ElevatedButton(onPressed: () => send('MSG:${msgCtrl.text}'), child: const Text('KIRIM PESAN KE LAYAR TEMAN')),
            ],
            if (mode == 'target') ...[
              const Text('Pencet tombol ini cuma kalau kamu izinkan temanmu ngirim perintah ke HP ini.'),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: listen, child: const Text('IZINKAN & TUNGGU PERINTAH')),
              TextButton(
                onPressed: () {
                  sub?.cancel();
                  setState(() => status = 'Berhenti, koneksi diputus');
                },
                child: const Text('Berhenti'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
