import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'signaling.dart';

class VideoCallPage extends StatefulWidget {
  final RTCVideoRenderer localRenderer;
  final RTCVideoRenderer remoteRenderer;
  final ValueNotifier<MediaStream?> remoteStreamNotifier;
  final WebRTCSignaling? signaling;
  final VoidCallback? onEndCall;

  const VideoCallPage({
    super.key,
    required this.localRenderer,
    required this.remoteRenderer,
    required this.remoteStreamNotifier,
    required this.signaling,
    this.onEndCall,
  });

  @override
  State<VideoCallPage> createState() => _VideoCallPageState();
}

class _VideoCallPageState extends State<VideoCallPage> {
  bool _isMuted = false;
  bool _isVideoOff = false;
  bool _isSpeakerOn = true;
  bool _isRemoteVideoReady = false;
  bool _isDisconnecting = false;

  @override
  void initState() {
    super.initState();
    print('📱 VideoCallPage: initState');

    // Listen for remote stream updates
    widget.remoteStreamNotifier.addListener(_handleRemoteStreamUpdate);

    // Check if stream already available
    _checkInitialStream();
  }

  void _checkInitialStream() {
    final stream = widget.remoteStreamNotifier.value;
    print('🔍 Checking initial stream: ${stream != null}');

    print('🎥 Video tracks isNull: ${stream != null}');
    if (stream != null) {
      final videoTracks = stream.getVideoTracks();
      print('🎥 Video tracks available: ${videoTracks.length}');

      if (videoTracks.isNotEmpty) {
        _handleRemoteStreamUpdate();
      }
    }
  }

  void _handleRemoteStreamUpdate() {
    if (_isDisconnecting) return;

    final stream = widget.remoteStreamNotifier.value;
    if (stream != null && mounted) {
      final videoTracks = stream.getVideoTracks();
      final hasVideo = videoTracks.isNotEmpty;

      print('✅ Remote stream update - Video tracks: ${videoTracks.length}');

      setState(() {
        widget.remoteRenderer.srcObject = stream;
        _isRemoteVideoReady = hasVideo;
      });

      if (hasVideo) {
        print('🎉 Remote video is ready!');
      }
    }
  }

  @override
  void dispose() {
    print('🗑️ VideoCallPage: dispose');
    _isDisconnecting = true;
    widget.remoteStreamNotifier.removeListener(_handleRemoteStreamUpdate);
    super.dispose();
  }

  void _toggleMute() {
    setState(() {
      _isMuted = !_isMuted;
    });

    final audioTracks = widget.localRenderer.srcObject?.getAudioTracks() ?? [];
    for (var track in audioTracks) {
      track.enabled = !_isMuted;
    }

    print('🎤 Audio ${_isMuted ? "muted" : "unmuted"}');
  }

  void _toggleVideo() {
    setState(() {
      _isVideoOff = !_isVideoOff;
    });

    final videoTracks = widget.localRenderer.srcObject?.getVideoTracks() ?? [];
    for (var track in videoTracks) {
      track.enabled = !_isVideoOff;
    }

    print('📹 Video ${_isVideoOff ? "disabled" : "enabled"}');
  }

  void _toggleSpeaker() {
    setState(() {
      _isSpeakerOn = !_isSpeakerOn;
    });

    // TODO: Implement platform-specific speaker toggle
    print('🔊 Speaker ${_isSpeakerOn ? "on" : "off"}');
  }

  Future<void> _endCall() async {
    if (_isDisconnecting) return;

    print('📞 Ending call...');
    setState(() {
      _isDisconnecting = true;
    });

    // Notify the other party through signaling
    widget.signaling?.endCall();

    // Give time for the signal to be sent
    await Future.delayed(const Duration(milliseconds: 300));

    // Call the callback (handles navigation)
    if (widget.onEndCall != null) {
      widget.onEndCall!();
    } else {
      // Fallback navigation if no callback provided
      if (mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  bool _hasRemoteVideo() {
    if (!_isRemoteVideoReady) return false;

    final stream = widget.remoteRenderer.srcObject;
    if (stream == null) return false;

    final videoTracks = stream.getVideoTracks();
    return videoTracks.isNotEmpty && videoTracks.first.enabled == true;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.remoteRenderer.srcObject != null) {
      final videoTracks = widget.remoteRenderer.srcObject!.getVideoTracks();
      print('🎥 Build: Video tracks = ${videoTracks.length}, Ready = $_isRemoteVideoReady');
    }

    return WillPopScope(
      onWillPop: () async {
        await _endCall();
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // Remote video (full screen)
            Positioned.fill(
              child: _hasRemoteVideo()
                  ? RTCVideoView(
                widget.remoteRenderer,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              )
                  : Container(
                color: Colors.black,
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const CircularProgressIndicator(color: Colors.white),
                      const SizedBox(height: 20),
                      Text(
                        widget.remoteStreamNotifier.value == null
                            ? 'Connecting to call...'
                            : 'Waiting for video...',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.remoteStreamNotifier.value != null
                            ? 'Remote stream received'
                            : 'Establishing connection',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.6),
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Local video (small preview)
            Positioned(
              top: 50,
              right: 20,
              width: 120,
              height: 160,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white, width: 2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: _isVideoOff
                      ? Container(
                    color: Colors.grey[900],
                    child: const Center(
                      child: Icon(
                        Icons.videocam_off,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                  )
                      : RTCVideoView(
                    widget.localRenderer,
                    mirror: true,
                    objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
                  ),
                ),
              ),
            ),

            // Top bar with call info
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.7),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _isRemoteVideoReady ? Icons.call : Icons.hourglass_empty,
                      color: _isRemoteVideoReady ? Colors.green : Colors.orange,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _isRemoteVideoReady ? 'Connected' : 'Connecting...',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom controls
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Colors.black.withOpacity(0.8),
                      Colors.transparent,
                    ],
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildControlButton(
                      icon: _isMuted ? Icons.mic_off : Icons.mic,
                      label: _isMuted ? 'Unmute' : 'Mute',
                      onPressed: _toggleMute,
                      backgroundColor: _isMuted
                          ? Colors.red
                          : Colors.white.withOpacity(0.2),
                      iconColor: Colors.white,
                    ),
                    _buildControlButton(
                      icon: _isVideoOff ? Icons.videocam_off : Icons.videocam,
                      label: _isVideoOff ? 'Video On' : 'Video Off',
                      onPressed: _toggleVideo,
                      backgroundColor: _isVideoOff
                          ? Colors.red
                          : Colors.white.withOpacity(0.2),
                      iconColor: Colors.white,
                    ),
                    _buildControlButton(
                      icon: Icons.call_end,
                      label: 'End',
                      onPressed: _isDisconnecting ? () {} : _endCall,
                      backgroundColor: _isDisconnecting
                          ? Colors.grey
                          : Colors.red,
                      iconColor: Colors.white,
                    ),
                    _buildControlButton(
                      icon: _isSpeakerOn ? Icons.volume_up : Icons.volume_off,
                      label: _isSpeakerOn ? 'Speaker' : 'Speaker Off',
                      onPressed: _toggleSpeaker,
                      backgroundColor: Colors.white.withOpacity(0.2),
                      iconColor: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
    required Color backgroundColor,
    required Color iconColor,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(50),
          child: InkWell(
            onTap: onPressed,
            borderRadius: BorderRadius.circular(50),
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(50),
              ),
              child: Icon(
                icon,
                color: iconColor,
                size: 28,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}