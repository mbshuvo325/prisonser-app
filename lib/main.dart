import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'calling_page.dart';
import 'incoming_call_page.dart';
import 'signaling.dart';
import 'video_call_page.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Prisoner Calling Demo',
      theme: ThemeData.light(),
      home: const PrisonerInput(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class PrisonerInput extends StatefulWidget {
  const PrisonerInput({super.key});

  @override
  State<PrisonerInput> createState() => _PrisonerInputState();
}

class _PrisonerInputState extends State<PrisonerInput> {
  final TextEditingController _calleeController = TextEditingController();

  String? prisonerNo = '';

  void submitId() {
    if (_calleeController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a prisoner number')),
      );
      return;
    }

    setState(() {
      prisonerNo = _calleeController.text;
    });

    Navigator.pushReplacement(
        context,
        MaterialPageRoute(
            builder: (context) => HomePage(userId: prisonerNo)
        )
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Prisoner'),
      ),
      body: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextField(
                controller: _calleeController,
                decoration: const InputDecoration(
                  labelText: "Enter Prisoner No",
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    vertical: 15,
                    horizontal: 20,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                onPressed: submitId,
                child: const Text("Submit"),
              ),
            ],
          )
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  final String? userId;
  const HomePage({super.key, required this.userId});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _localRenderer = RTCVideoRenderer();
  final _remoteRenderer = RTCVideoRenderer();
  WebRTCSignaling? signaling;
  final ValueNotifier<MediaStream?> _remoteStreamNotifier = ValueNotifier(null);

  String? caller = '';
  bool _isInitializing = true;

  @override
  void initState() {
    super.initState();
    _initializeSignaling();
  }

  Future<void> _initializeSignaling() async {
    caller = widget.userId;

    print('═══════════════════════════════════════');
    print('🚀 Initializing signaling for user: $caller');
    print('═══════════════════════════════════════');

    try {
      signaling = WebRTCSignaling(
        roomId: "test-room",
        userId: caller!,
        localRenderer: _localRenderer,
        remoteRenderer: _remoteRenderer,
        remoteStreamNotifier: _remoteStreamNotifier,
      );

      // Handle incoming call
      signaling!.onIncomingCall = (callerId, roomId) {
        print('═══════════════════════════════════════');
        print('📞 INCOMING CALL from: $callerId');
        print('═══════════════════════════════════════');

        if (!mounted) return;

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => IncomingCallPage(
              callerId: callerId,
              onAccept: () async {
                print('═══════════════════════════════════════');
                print('✅ USER ACCEPTED CALL from: $callerId');
                print('═══════════════════════════════════════');

                try {
                  await signaling!.acceptCall(callerId);
                  print('✅ Accept call completed');

                  if (!mounted) return;

                  // Small delay to ensure peer connection is ready
                  await Future.delayed(const Duration(milliseconds: 300));

                  Navigator.pushReplacement(
                    context,
                    MaterialPageRoute(
                      builder: (_) => VideoCallPage(
                        localRenderer: _localRenderer,
                        remoteRenderer: _remoteRenderer,
                        signaling: signaling,
                        onEndCall: () {
                          //signaling?.dispose();
                          Navigator.of(context).popUntil((route) => route.isFirst);
                        }, remoteStreamNotifier: _remoteStreamNotifier,
                      ),
                    ),
                  );
                } catch (e) {
                  print('❌ Error accepting call: $e');
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to accept call: $e')),
                    );
                  }
                }
              },
              onReject: () {
                print('❌ USER REJECTED CALL from: $callerId');
                signaling!.rejectCall(callerId);
              },
              signaling: signaling!,
            ),
          ),
        );
      };

      // Handle call accepted (for caller side)
      signaling!.onCallAccepted = () async {
        print('═══════════════════════════════════════');
        print('✅ CALL ACCEPTED BY CALLEE');
        print('═══════════════════════════════════════');

        try {
          // Create offer immediately
          await signaling!.createOffer();
          print('✅ Offer created and sent');

          // Small delay to ensure offer is processed
          await Future.delayed(const Duration(milliseconds: 500));

          if (!mounted) return;

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => VideoCallPage(
                localRenderer: _localRenderer,
                remoteRenderer: _remoteRenderer,
                remoteStreamNotifier: _remoteStreamNotifier,
                signaling: signaling,
                onEndCall: () {
                  //signaling?.dispose();
                  Navigator.of(context).popUntil((route) => route.isFirst);
                },
              ),
            ),
          );
        } catch (e) {
          print('❌ Error after call accepted: $e');
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Call setup failed: $e')),
            );
          }
        }
      };

      signaling!.onCallRejected = () {
        print('❌ CALL WAS REJECTED');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Call was rejected')),
          );
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      };

      await signaling!.init();
      print('✅ Signaling initialized successfully');

      setState(() {
        _isInitializing = false;
      });
    } catch (e) {
      print('❌ Error initializing signaling: $e');
      setState(() {
        _isInitializing = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Initialization failed: $e')),
        );
      }
    }
  }

  @override
  void dispose() {
    print('🧹 Disposing HomePage...');
    //_localRenderer.dispose();
    //_remoteRenderer.dispose();
    //signaling?.dispose();
    super.dispose();
  }

  void _callUser() async {
    String calleeId = '01722634558';

    if (calleeId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No callee ID specified')),
      );
      return;
    }

    print('═══════════════════════════════════════');
    print('📞 INITIATING CALL to: $calleeId');
    print('═══════════════════════════════════════');

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CallingPage(
          calleeId: calleeId,
          signaling: signaling!,
          localRenderer: _localRenderer,
          remoteRenderer: _remoteRenderer,
          onCancel: () {
            print('❌ USER CANCELLED CALL');
            signaling?.rejectCall(calleeId);
            Navigator.pop(context);
          },
        ),
      ),
    );

    try {
      await signaling!.makeCall(calleeId);
      print('✅ Call initiated successfully');
    } catch (e) {
      print('❌ Error making call: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to make call: $e')),
        );
        Navigator.pop(context);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Contact List'),
        actions: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Center(
              child: Text(
                'ID: $caller',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),
        ],
      ),
      body: _isInitializing
          ? const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 20),
            Text('Initializing...'),
          ],
        ),
      )
          : Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListView.builder(
              shrinkWrap: true,
              itemCount: 1,
              itemBuilder: (context, index) {
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      radius: 20,
                      child: Center(
                        child: SvgPicture.asset('assets/images/user.svg'),
                      ),
                    ),
                    title: const Text('Mr. Rahim'),
                    subtitle: const Text('01722634558'),
                    trailing: SizedBox(
                      width: 111,
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: _callUser,
                            icon: const Icon(
                              Icons.video_camera_back_rounded,
                              color: Colors.green,
                            ),
                          ),
                          const SizedBox(width: 15),
                          IconButton(
                            onPressed: () {
                              // Audio call functionality
                            },
                            icon: const Icon(
                              Icons.call,
                              color: Colors.blue,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}