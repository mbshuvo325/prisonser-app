import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

import 'signaling.dart';

class IncomingCallPage extends StatefulWidget {
  final String callerId;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final WebRTCSignaling signaling;

  const IncomingCallPage({super.key, required this.callerId, required this.onAccept, required this.onReject,required this.signaling});

  @override
  State<IncomingCallPage> createState() => _IncomingCallPageState();
}

class _IncomingCallPageState extends State<IncomingCallPage> {
  final AudioPlayer player = AudioPlayer();

  @override
  void initState() {
    super.initState();
    _playRingtone();
  }

  void _playRingtone() async {
    await player.setLoopMode(LoopMode.one);
    await player.setAsset('assets/ringtone/ringtone.mp3');
    player.play();
    // Listen for caller hang-up / call rejection
    widget.signaling.socket.on('call-rejected', (_) {
      player.stop();
      if (mounted) Navigator.pop(context); // Close the incoming call screen
    });
  }

  @override
  void dispose() {
    player.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black.withOpacity(0.8),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.call, size: 120, color: Colors.white),
            const SizedBox(height: 20),
            Text('Incoming Call', style: const TextStyle(color: Colors.white, fontSize: 26)),
            const SizedBox(height: 10),
            Text('From: ${widget.callerId}', style: const TextStyle(color: Colors.white70, fontSize: 18)),
            const SizedBox(height: 50),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                FloatingActionButton(
                  backgroundColor: Colors.red,
                  onPressed: () {
                    player.stop();
                    widget.onReject();
                    Navigator.pop(context);
                  },
                  child: const Icon(Icons.call_end, color: Colors.white),
                ),
                FloatingActionButton(
                  backgroundColor: Colors.green,
                  onPressed: () {
                    player.stop();
                    widget.onAccept();
                  },
                  child: const Icon(Icons.call, color: Colors.white),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
