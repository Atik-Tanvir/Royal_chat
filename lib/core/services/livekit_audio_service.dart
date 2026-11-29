import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:livekit_client/livekit_client.dart';
import 'package:permission_handler/permission_handler.dart';
import '../config/livekit_config.dart';
import 'livekit_token_service.dart';

/// Callback signatures for LiveKit audio/video events
typedef ActiveSpeakersCallback = void Function(List<Participant> speakers);
typedef ConnectionStateCallback = void Function(ConnectionState state);

/// Service to manage real-time WebRTC audio & video rooms via LiveKit.
class LiveKitAudioService {
  Room? _room;
  EventsListener<RoomEvent>? _listener;

  ActiveSpeakersCallback? onActiveSpeakersChanged;
  ConnectionStateCallback? onConnectionStateChanged;
  VoidCallback? onRoomDisconnected;
  VoidCallback? onTracksChanged;

  bool _isMicEnabled = false;
  bool get isMicEnabled => _isMicEnabled;

  bool _isCameraEnabled = false;
  bool get isCameraEnabled => _isCameraEnabled;

  bool get isConnected => _room?.connectionState == ConnectionState.connected;

  String? _currentRoomId;
  String? get currentRoomId => _currentRoomId;

  Room? get room => _room;

  VideoTrack? get localVideoTrack {
    final pubs = _room?.localParticipant?.videoTrackPublications;
    if (pubs == null) return null;
    for (final pub in pubs) {
      if (pub.track is VideoTrack && !(pub.muted)) {
        return pub.track as VideoTrack;
      }
    }
    return null;
  }

  List<VideoTrack> get remoteVideoTracks {
    final list = <VideoTrack>[];
    final participants = _room?.remoteParticipants.values;
    if (participants == null) return list;
    for (final p in participants) {
      for (final pub in p.videoTrackPublications) {
        if (pub.subscribed && pub.track is VideoTrack && !(pub.muted)) {
          list.add(pub.track as VideoTrack);
        }
      }
    }
    return list;
  }

  /// Connect to a LiveKit room as an audio/video participant.
  Future<bool> connect({
    required String roomId,
    required String userId,
    required String userName,
    bool enableVideoOnJoin = false,
    bool enableAudioOnJoin = false,
  }) async {
    try {
      await disconnect();

      _currentRoomId = roomId;

      final token = LiveKitTokenService.generateRoomToken(
        roomName: roomId,
        participantIdentity: userId,
        participantName: userName,
        canPublish: true,
        canSubscribe: true,
      );

      _room = Room(
        roomOptions: const RoomOptions(
          adaptiveStream: true,
          dynacast: true,
          defaultAudioPublishOptions: AudioPublishOptions(dtx: true),
          defaultVideoPublishOptions: VideoPublishOptions(simulcast: true),
        ),
      );

      _listener = _room!.createListener();
      _listener!
        ..on<ActiveSpeakersChangedEvent>((event) {
          onActiveSpeakersChanged?.call(event.speakers);
        })
        ..on<RoomDisconnectedEvent>((event) {
          _isMicEnabled = false;
          _isCameraEnabled = false;
          onRoomDisconnected?.call();
        })
        ..on<TrackSubscribedEvent>((_) => onTracksChanged?.call())
        ..on<TrackUnsubscribedEvent>((_) => onTracksChanged?.call())
        ..on<LocalTrackPublishedEvent>((_) => onTracksChanged?.call())
        ..on<LocalTrackUnpublishedEvent>((_) => onTracksChanged?.call())
        ..on<TrackMutedEvent>((_) => onTracksChanged?.call())
        ..on<TrackUnmutedEvent>((_) => onTracksChanged?.call());

      await _room!.connect(
        LiveKitConfig.url,
        token,
        fastConnectOptions: FastConnectOptions(
          microphone: TrackOption(enabled: enableAudioOnJoin),
          camera: TrackOption(enabled: enableVideoOnJoin),
        ),
      );

      _isMicEnabled = enableAudioOnJoin;
      _isCameraEnabled = enableVideoOnJoin;
      return true;
    } catch (e) {
      debugPrint('[LiveKitAudioService] Connection failed: $e');
      return false;
    }
  }

  /// Request microphone permission and publish local audio track (taking a seat or 1v1 call).
  Future<bool> enableMicrophone() async {
    try {
      if (!kIsWeb) {
        final status = await Permission.microphone.request();
        if (!status.isGranted) {
          debugPrint('[LiveKitAudioService] Microphone permission not granted');
          return false;
        }
      }

      if (_room == null || !isConnected) {
        debugPrint('[LiveKitAudioService] Room not connected');
        return false;
      }

      await _room!.localParticipant?.setMicrophoneEnabled(true);
      _isMicEnabled = true;
      onTracksChanged?.call();
      return true;
    } catch (e) {
      debugPrint('[LiveKitAudioService] Failed to enable microphone: $e');
      return false;
    }
  }

  /// Enable or disable local camera track for Video Live / 1v1 Video Calls.
  Future<bool> setCameraEnabled(bool enabled) async {
    try {
      if (enabled && !kIsWeb) {
        final status = await Permission.camera.request();
        if (!status.isGranted) {
          debugPrint('[LiveKitAudioService] Camera permission not granted');
          return false;
        }
      }

      if (_room == null || !isConnected) {
        debugPrint('[LiveKitAudioService] Cannot toggle camera; room not connected');
        return false;
      }

      await _room!.localParticipant?.setCameraEnabled(enabled);
      _isCameraEnabled = enabled;
      onTracksChanged?.call();
      return true;
    } catch (e) {
      debugPrint('[LiveKitAudioService] Failed to set camera ($enabled): $e');
      return false;
    }
  }

  /// Mute or unmute the local microphone.
  Future<void> setMicrophoneMuted(bool muted) async {
    try {
      if (_room == null || !isConnected) return;
      await _room!.localParticipant?.setMicrophoneEnabled(!muted);
      _isMicEnabled = !muted;
      onTracksChanged?.call();
    } catch (e) {
      debugPrint('[LiveKitAudioService] Failed to set microphone state: $e');
    }
  }

  /// Disable microphone when leaving a speaker seat.
  Future<void> disableMicrophone() async {
    try {
      if (_room == null || !isConnected) return;
      await _room!.localParticipant?.setMicrophoneEnabled(false);
      _isMicEnabled = false;
      onTracksChanged?.call();
    } catch (e) {
      debugPrint('[LiveKitAudioService] Failed to disable microphone: $e');
    }
  }

  /// Disconnect and release audio/video resources.
  Future<void> disconnect() async {
    try {
      _isMicEnabled = false;
      _isCameraEnabled = false;
      _currentRoomId = null;
      await _listener?.dispose();
      _listener = null;
      await _room?.disconnect();
      await _room?.dispose();
      _room = null;
    } catch (e) {
      debugPrint('[LiveKitAudioService] Error during disconnect: $e');
    }
  }
}
