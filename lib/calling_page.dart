import 'package:callingapp/signaling.dart';
import 'package:callingapp/video_call_page.dart' hide WebRTCSignaling;
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

class CallingPage extends StatefulWidget {
  final String calleeId;
  final VoidCallback onCancel;
  final WebRTCSignaling signaling;
  final RTCVideoRenderer localRenderer;
  final RTCVideoRenderer remoteRenderer;

  const CallingPage({super.key, required this.calleeId, required this.onCancel,required this.signaling, required this.localRenderer, required this.remoteRenderer});

  @override
  State<CallingPage> createState() => _CallingPageState();
}

class _CallingPageState extends State<CallingPage> {

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    // widget.signaling.onCallAccepted = () {
    //   print('Call accepted from calling');
    //   Navigator.pushReplacement(
    //     context,
    //     MaterialPageRoute(
    //       builder: (_) => VideoCallPage(
    //         localRenderer: widget.localRenderer,
    //         remoteRenderer: widget.remoteRenderer,
    //       ),
    //     ),
    //   );
    //   widget.signaling.createOffer();
    // };
  }

  @override
  void dispose() {
    // widget.localRenderer.dispose();
    // widget.remoteRenderer.dispose();
    // widget.signaling.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black87,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.call, size: 100, color: Colors.white),
            const SizedBox(height: 20),
            Text('Calling ${widget.calleeId}...', style: const TextStyle(color: Colors.white, fontSize: 24)),
            const SizedBox(height: 50),
            FloatingActionButton(
              backgroundColor: Colors.red,
              onPressed: widget.onCancel,
              child: const Icon(Icons.call_end, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
