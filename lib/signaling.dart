import 'package:flutter/cupertino.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

import 'config/apiConfig.dart';

class WebRTCSignaling {
  late IO.Socket socket;
  RTCPeerConnection? peerConnection;
  MediaStream? localStream;
  final RTCVideoRenderer localRenderer;
  final RTCVideoRenderer remoteRenderer;
  final ValueNotifier<MediaStream?> remoteStreamNotifier;

  final String roomId;
  final String userId;

  Function(String callerId, String roomId)? onIncomingCall;
  Function()? onCallAccepted;
  Function()? onCallRejected;
  Function()? onCallEnded;

  bool _isInitialized = false;
  String? _remoteUserId;
  bool _isCaller = false;

  WebRTCSignaling({
    required this.roomId,
    required this.userId,
    required this.localRenderer,
    required this.remoteRenderer,
    required this.remoteStreamNotifier,
  });

  final Map<String, dynamic> iceServers = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ],
    'sdpSemantics': 'unified-plan'
  };

  Future<void> init() async {
    if (_isInitialized) {
      print('⚠️ Already initialized');
      return;
    }

    print('🚀 Initializing WebRTC Signaling for user: $userId');

    await localRenderer.initialize();
    await remoteRenderer.initialize();
    print('✅ Renderers initialized');

    // Initialize local stream first
    await _initLocalStream();

    // Connect to signaling server
    socket = IO.io(
      apiUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .setReconnectionDelay(1000)
          .enableReconnection()
          .build(),
    );

    _setupSocketListeners();
    socket.connect();

    _isInitialized = true;
  }

  void _setupSocketListeners() {
    socket.onConnect((_) {
      print("✅ Connected to signaling server");
      socket.emit("register", userId);
      print("📝 Registered with userId: $userId");
    });

    socket.onDisconnect((_) {
      print("❌ Disconnected from signaling server");
    });

    socket.onConnectError((data) {
      print("❌ Connection error: $data");
    });

    // Incoming call
    socket.on('incoming-call', (data) {
      print('📞 Incoming call from: ${data['from']}');
      String callerId = data['from'];
      String roomId = data['roomId'];
      _remoteUserId = callerId;
      _isCaller = false;
      onIncomingCall?.call(callerId, roomId);
    });

    socket.on('call-accepted', (data) {
      print('✅ Call accepted by: ${data['from'] ?? 'unknown'}');
      _remoteUserId = data['from'];
      onCallAccepted?.call();
    });

    socket.on('call-rejected', (_) {
      print('❌ Call rejected');
      onCallRejected?.call();
    });

    socket.on('call-ended', (data) {
      print('❌ Call ended by: ${data['from']}');
      onCallEnded?.call();
    });

    socket.on('user-disconnected', (data) {
      print('❌ User disconnected: ${data['userId']}');
      if (data['userId'] == _remoteUserId) {
        onCallEnded?.call();
      }
    });

    // NEW: Callee signals they're ready
    socket.on('callee-ready', (data) async {
      print('✅ Callee is ready, creating offer now...');
      try {
        await createOffer();
      } catch (e) {
        print('❌ Error creating offer after callee ready: $e');
      }
    });

    socket.on('offer', (data) async {
      print('📥 Received offer from: ${data['from'] ?? 'unknown'}');
      try {
        await _handleOffer(data['sdp'], data['from']);
      } catch (e) {
        print('❌ Error handling offer: $e');
      }
    });

    socket.on('answer', (data) async {
      print('📥 Received answer from: ${data['from'] ?? 'unknown'}');
      try {
        await _handleAnswer(data['sdp']);
      } catch (e) {
        print('❌ Error handling answer: $e');
      }
    });

    socket.on('ice-candidate', (data) async {
      print('📥 Received ICE candidate');
      try {
        final candidateMap = data['candidate'];
        if (candidateMap != null && peerConnection != null) {
          final candidate = RTCIceCandidate(
            candidateMap['candidate'],
            candidateMap['sdpMid'],
            candidateMap['sdpMLineIndex'],
          );
          await peerConnection?.addCandidate(candidate);
          print('✅ Added ICE candidate');
        }
      } catch (e) {
        print('❌ Error adding ICE candidate: $e');
      }
    });
  }

  Future<void> _initLocalStream() async {
    try {
      print('🎥 Requesting media permissions...');
      localStream = await navigator.mediaDevices.getUserMedia({
        'video': {
          'facingMode': 'user',
          'width': {'ideal': 1280},
          'height': {'ideal': 720}
        },
        'audio': true
      });
      localRenderer.srcObject = localStream;
      print('✅ Local stream initialized with ${localStream?.getTracks().length} tracks');
    } catch (e) {
      print('❌ Error initializing local stream: $e');
      rethrow;
    }
  }

  Future<void> _createPeerConnection() async {
    if (peerConnection != null) {
      print('⚠️ Peer connection already exists, skipping creation');
      return;
    }

    try {
      print('🔗 Creating peer connection...');
      peerConnection = await createPeerConnection(iceServers);

      // Add local tracks
      if (localStream != null) {
        localStream!.getTracks().forEach((track) {
          peerConnection?.addTrack(track, localStream!);
          print('✅ Added local track: ${track.kind}');
        });
      }

      // Handle remote stream
      peerConnection?.onTrack = (event) {
        print('📺 Received remote track: ${event.track.kind}');
        if (event.streams.isNotEmpty) {
          remoteRenderer.srcObject = event.streams[0];
          remoteStreamNotifier.value = event.streams[0];
          print('✅ Remote stream set to renderer with ${event.streams[0].getVideoTracks().length} video tracks');
        }
      };

      // Handle ICE candidates
      peerConnection?.onIceCandidate = (RTCIceCandidate? candidate) {
        if (candidate != null) {
          print('📤 Sending ICE candidate');
          socket.emit('ice-candidate', {
            'to': _remoteUserId,
            'roomId': roomId,
            'candidate': candidate.toMap(),
          });
        }
      };

      peerConnection?.onConnectionState = (state) {
        print('🔄 Connection state: $state');
        if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
            state == RTCPeerConnectionState.RTCPeerConnectionStateClosed ||
            state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
          onCallEnded?.call();
        }
      };

      peerConnection?.onIceConnectionState = (state) {
        print('🧊 ICE connection state: $state');
      };

      peerConnection?.onSignalingState = (state) {
        print('📡 Signaling state: $state');
      };

      peerConnection?.onIceGatheringState = (state) {
        print('🔍 ICE gathering state: $state');
      };

      print('✅ Peer connection created successfully');
    } catch (e) {
      print('❌ Error creating peer connection: $e');
      rethrow;
    }
  }

  Future<void> makeCall(String to) async {
    print('📞 Making call to: $to');
    _remoteUserId = to;
    _isCaller = true;
    socket.emit('call-user', {'to': to, 'roomId': roomId, 'from': userId});
  }

  Future<void> acceptCall(String callerId) async {
    print('✅ Accepting call from: $callerId');
    _remoteUserId = callerId;
    _isCaller = false;

    // Create peer connection FIRST
    await _createPeerConnection();

    // THEN send accept AND ready signal
    socket.emit('accept-call', {'to': callerId, 'roomId': roomId, 'from': userId});

    // Small delay to ensure accept is processed first
    await Future.delayed(const Duration(milliseconds: 100));

    // Signal that we're ready to receive offer
    socket.emit('callee-ready', {'to': callerId, 'roomId': roomId, 'from': userId});
    print('✅ Sent callee-ready signal to caller');
  }

  void rejectCall(String callerId) {
    print('❌ Rejecting call from: $callerId');
    socket.emit('reject-call', {'to': callerId, 'from': userId});
  }

  void endCall() {
    print('📞 Ending call with: $_remoteUserId');
    if (_remoteUserId != null) {
      socket.emit('end-call', {
        'to': _remoteUserId,
        'from': userId,
      });
    }
  }

  Future<void> createOffer() async {
    try {
      print('📤 Creating offer...');

      // Create peer connection if not exists (for caller)
      if (peerConnection == null) {
        await _createPeerConnection();
      }

      if (peerConnection == null) {
        throw Exception('Peer connection is null');
      }

      final offer = await peerConnection!.createOffer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': true,
      });

      await peerConnection!.setLocalDescription(offer);
      print('✅ Local description set (offer)');

      socket.emit('offer', {
        'to': _remoteUserId,
        'roomId': roomId,
        'from': userId,
        'sdp': {'sdp': offer.sdp, 'type': offer.type}
      });
      print('📤 Offer sent to: $_remoteUserId');
    } catch (e) {
      print('❌ Error creating offer: $e');
      rethrow;
    }
  }

  Future<void> _handleOffer(dynamic remoteSdp, String? from) async {
    try {
      print('📥 Handling offer from: $from');

      if (_remoteUserId == null && from != null) {
        _remoteUserId = from;
      }

      // Ensure peer connection exists
      if (peerConnection == null) {
        await _createPeerConnection();
      }

      if (peerConnection == null) {
        throw Exception('Peer connection is null');
      }

      await peerConnection!.setRemoteDescription(
          RTCSessionDescription(remoteSdp['sdp'], remoteSdp['type'])
      );
      print('✅ Remote description set (offer)');

      final answer = await peerConnection!.createAnswer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': true,
      });

      await peerConnection!.setLocalDescription(answer);
      print('✅ Local description set (answer)');

      socket.emit('answer', {
        'to': _remoteUserId,
        'roomId': roomId,
        'from': userId,
        'sdp': {'sdp': answer.sdp, 'type': answer.type}
      });
      print('📤 Answer sent to: $_remoteUserId');
    } catch (e) {
      print('❌ Error handling offer: $e');
      rethrow;
    }
  }

  Future<void> _handleAnswer(dynamic remoteSdp) async {
    try {
      print('📥 Handling answer...');

      if (peerConnection == null) {
        throw Exception('Peer connection is null when handling answer');
      }

      await peerConnection!.setRemoteDescription(
        RTCSessionDescription(remoteSdp['sdp'], remoteSdp['type']),
      );
      print('✅ Remote description set (answer)');
    } catch (e) {
      print('❌ Error handling answer: $e');
      rethrow;
    }
  }

  Future<void> dispose() async {
    print('🧹 Disposing WebRTC resources...');
    await peerConnection?.close();
    await localStream?.dispose();
    socket.disconnect();
    socket.dispose();
    _isInitialized = false;
    peerConnection = null;
    print('✅ Resources disposed');
  }
}