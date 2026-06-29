# WebRTC & Native Channel Demo Showcase

An educational, hands-on demo application designed to showcase and learn WebRTC 1:1 video/audio calling in Flutter, along with complex native Android integrations using MethodChannels and EventChannels.

This project is built for **demo and learning purposes**, serving as an implementation guide for state-driven WebRTC signaling, custom platform-specific native bridges, and clean application architecture in Flutter.

## 🚀 Features & Learning Objectives

- **1:1 WebRTC calling:** Learn how to manage the peer connection lifecycle, SDP offers/answers, and trickle ICE candidates.
- **Firebase Signaling:** Practical implementation of a signaling channel using Firestore collections and Realtime Database presence detection.
- **WebRTC DataChannels:** Showcase direct peer-to-peer chat text messaging and media state sync without database roundtrips.
- **Native Android Bridge Showcase:**
  - **Microphone Level EventChannel:** Demonstrates streaming real-time sensor/audio feedback from Kotlin to Flutter using a custom EventChannel.
  - **High-Priority Calling Notifications:** Learn to wake up the app and invoke full-screen intents for incoming alerts.
  - **Ringtone Management:** Programmatic system media playback using Kotlin `MediaPlayer`.
  - **Picture-in-Picture (PiP):** Learn to sync Flutter call states with Android's native PiP life-cycle triggers.

## 🛠 Architecture & State Management

- **Clean Architecture:** Separated into `core`, `data`, `domain`, and `presentation` layers.
- **State Management:** BLoC is used extensively (`CallBloc`, `ChatBloc`, `PresenceBloc`) to keep UI components purely reactive and decoupled from WebRTC or Firebase SDKs.
- **Signalling:** A `FirestoreSignallingService` handles the exchange of SDP offers/answers and trickles ICE candidates.
- **WebRTC Service:** All peer connection lifecycle, track management, and media constraints are cleanly contained in `WebRTCService`.

## 📊 System Architecture & Data Flow

### 1. Tech Stack Overview

```
Flutter App
├── Presentation Layer  → Screens + Widgets + BLoCs (flutter_bloc)
├── Domain Layer        → Models (CallModel, UserModel, ChatMessage, CallStatus)
│                         Repository (CallRepository) — the single orchestrator
└── Data Layer
    ├── FirestoreSignallingService  (Cloud Firestore — signalling + user docs)
    ├── WebRTCService               (flutter_webrtc — P2P media + DataChannel)
    ├── PresenceService             (Firebase Realtime Database — online status)
    └── NotificationService         (Local push notifications)
```

**Key Dependencies:**
- `flutter_webrtc ^1.5.0` — WebRTC peer connection engine
- `cloud_firestore ^6.5.0` — Signalling channel & user registry
- `firebase_database ^12.4.2` — Real-time presence (auto-disconnect hooks)
- `flutter_bloc ^9.1.1` — State management
- `equatable` — Value equality for BLoC events/states
- `uuid` — Generates unique call IDs

### 2. Architecture Diagram

```
┌──────────────────────────────────────────────────────────────────┐
│                      PRESENTATION LAYER                          │
│                                                                  │
│  LoginScreen → LobbyScreen → PreCallScreen → CallScreen          │
│                              IncomingCallScreen ↗                │
│                                                                  │
│  BLoCs: LoginBloc  PresenceBloc  CallBloc  ChatBloc              │
└──────────────────────────┬───────────────────────────────────────┘
                           │ Events/States
┌──────────────────────────▼───────────────────────────────────────┐
│                       DOMAIN LAYER                               │
│                                                                  │
│  CallRepository  ←→  Models (CallModel, UserModel, ChatMessage)  │
│  (single orchestrator — BLoCs never touch services directly)     │
└──────────┬───────────────────────────────────────┬───────────────┘
           │                                       │
┌──────────▼───────────┐             ┌─────────────▼──────────────┐
│  FirestoreSignalling │             │       WebRTCService         │
│  Service             │             │                            │
│  • User docs         │             │  • RTCPeerConnection       │
│  • Call docs         │             │  • MediaStream (cam/mic)   │
│  • Signalling sub-   │             │  • RTCDataChannel (chat)   │
│    collection        │             │  • ICE candidate handling  │
└──────────┬───────────┘             └────────────────────────────┘
           │                               ↑ P2P (direct)
┌──────────▼───────────┐           ┌───────┴────────────────────┐
│  Cloud Firestore     │           │  Other Device (Peer B)     │
│  Firebase RTDB       │           │  (same app, different user)│
└──────────────────────┘           └────────────────────────────┘
```

### 3. Firestore Data Schema

```
Firestore
│
├── users/{userId}
│   ├── username: "Alice"
│   ├── online: true
│   ├── inCall: false
│   └── lastSeen: Timestamp
│
└── calls/{callId}            ← Created when caller initiates
    ├── callerId: "user-A-id"
    ├── callerName: "Alice"
    ├── calleeId: "user-B-id"
    ├── calleeName: "Bob"
    ├── status: "ringing" | "joining" | "connecting" | "ended" | "declined"
    ├── type: "video" | "audio"
    ├── createdAt: Timestamp
    ├── connectedAt: Timestamp (set when callee answers)
    └── signalling/           ← Subcollection (ICE + SDP)
        ├── {docId}
        │   ├── type: "offer"
        │   ├── senderId: "user-A-id"
        │   └── payload: { sdp, sdpType }
        ├── {docId}
        │   ├── type: "answer"
        │   ├── senderId: "user-B-id"
        │   └── payload: { sdp, sdpType }
        └── {docId}
            ├── type: "ice-candidate"
            ├── senderId: "user-A-id" or "user-B-id"
            └── payload: { candidate, sdpMid, sdpMLineIndex }

Firebase Realtime Database
└── status/{userId}
    ├── isOnline: true
    └── lastSeen: ServerValue.timestamp
```

> **Why two databases?** Firestore is great for querying (find calls where calleeId = me), but RTDB has a native `onDisconnect()` hook — the server automatically marks you offline if the connection drops, which Firestore cannot do natively.

### 4. Screen Navigation Flow

```
App Start
    │
    ▼
LoginScreen
  • User types their name
  • LoginBloc generates a UUID for userId (stored in SharedPreferences)
  • On success → navigates to LobbyScreen
    │
    ▼
LobbyScreen  (always listening for incoming calls)
  • Shows all other registered users
  • Online users: green dot | Offline: gray dot | In-call: orange "busy"
  • User taps another user:
      - Audio Call button → isVideoCall = false
      - Video Call button → isVideoCall = true
  • Requests camera/mic permissions first
    │                                    │
    ▼ (outgoing tap)                     ▼ (BLoC fires IncomingCallReceived)
PreCallScreen (outgoing)           IncomingCallScreen
  • Shows local camera preview      • Shows caller name
  • Mic/Camera toggle before call   • Accept / Decline buttons
  • "Start Call" → fires             • If accepted → navigates to
    InitiateCall event via BLoC        PreCallScreen (incoming)
    │
    ▼
CallScreen (active call)
  • Full-screen remote video (or avatar for voice calls)
  • Draggable local PiP (picture-in-picture) thumbnail
  • Controls: Mute, Camera, Speaker, Switch Cam, End Call, Chat
  • Chat overlay (slides in from side)
  • Auto-hides controls after 5s of inactivity
  • Duration timer starts on connected state
```

### 5. OUTGOING CALL — Full Step-by-Step Data Flow

> **Scenario:** Alice calls Bob (video call)

#### Phase A: Pre-Call Setup (PreCallScreen)

```
1. Alice taps Bob in LobbyScreen
2. App checks Bob's status: online=true, inCall=false ✓
3. Requests camera+microphone permissions
4. Navigates to PreCallScreen(callee: Bob, isVideoCall: true)
5. PreCallScreen calls:
     webRTCService.initializeLocalStream(videoEnabled: true)
     → navigator.mediaDevices.getUserMedia({audio: true, video: {...}})
     → Returns MediaStream (local camera + mic)
     → Displays in RTCVideoRenderer (local preview)
```

#### Phase B: Call Initiation (CallRepository.initiateCall)

```
6. Alice taps "Start Call"
7. PreCallScreen fires: callBloc.add(InitiateCall(calleeId: Bob.id, ...))
8. CallBloc._onInitiateCall → callRepository.initiateCall(...)

Inside CallRepository.initiateCall():

   a. Generate callId = UUID.v4()
   b. _isCaller = true
   c. Emit CallStatus.ringingOutgoing
   d. initializeLocalStream() — already done in PreCallScreen, returns cached stream
   e. initPeerConnection() → creates RTCPeerConnection with STUN/TURN servers
   f. Add local media tracks to peer connection
   g. Register onIceCandidate callback:
        → whenever ICE generates a candidate:
             signallingService.addIceCandidate(callId, senderId=Alice.id, candidate)
             → writes to Firestore: calls/{callId}/signalling/{newDoc}
                { type: "ice-candidate", senderId: Alice.id, payload: {...} }
   h. listenForSignalling(callId, myUserId=Alice.id):
        → Firestore snapshot on calls/{callId}/signalling
          where senderId != Alice.id
        → when type=="answer": setRemoteDescription(answer) → ICE starts
        → when type=="ice-candidate": addIceCandidate(candidate)
   i. listenForCallUpdates(callId):
        → Firestore doc snapshot on calls/{callId}
        → watches for status changes: declined, ended, failed
   j. createOffer(isVideoCall: true):
        → peerConnection.createOffer(constraints)
        → peerConnection.setLocalDescription(offer)   ← LOCAL SDP SET
        → Returns RTCSessionDescription (the SDP offer)
   k. signallingService.createCall(..., offer: sdpOffer):
        → Creates Firestore doc: calls/{callId}
          { callerId, callerName, calleeId, calleeName, status:"ringing", type:"video" }
        → Creates Firestore sub-doc: calls/{callId}/signalling/{auto-id}
          { type:"offer", senderId: Alice.id, payload: { sdp, sdpType } }
   l. setUserInCall(Alice.id, true) → Firestore users/Alice: { inCall: true }
   m. Start 60-second ringing timeout timer
```

#### Phase C: Bob Receives the Call (Callee Side)

```
9.  CallRepository.startListeningForCalls() was already running on Bob's device
    → Firestore query: calls where calleeId == Bob.id AND status == "ringing"
    → DocumentChangeType.added fires
    → _incomingCallController.add(CallModel)

10. CallBloc._subscribeToRepository() listens to incomingCallStream:
    → add(IncomingCallReceived(callModel))

11. CallBloc._onIncomingCallReceived:
    → Only if state.status == idle (prevents double-ring)
    → emit(state.copyWith(status: ringingIncoming, callModel: callModel))
    → NotificationService.showIncomingCallNotification(callerName: "Alice")
    → callRepository.listenForCallCancellation(callId):
         • Starts 60s timeout on Bob's side too
         • Listens to calls/{callId} for status: ended/declined

12. LobbyScreen BlocListener detects ringingIncoming:
    → Navigator.push(IncomingCallScreen)
```

#### Phase D: Bob Accepts the Call (CallRepository.acceptCall)

```
13. Bob taps "Accept" in IncomingCallScreen
14. Navigates to PreCallScreen(incomingCall: callModel, isVideoCall: true)
15. Bob taps "Join Call"
    → callBloc.add(SetCallJoining(callId))
       → signallingService.updateCallStatus(callId, 'joining')
          → Firestore: calls/{callId}.status = "joining"
       → Alice's listenForCallUpdates fires: status == "joining"
          → Alice emits CallStatus.joining, cancels ringing timer
    → callBloc.add(AcceptCall(callModel, videoEnabled: true))

Inside CallRepository.acceptCall():

   a. _currentCallId = callModel.callId
   b. _isCaller = false
   c. emit CallStatus.connecting
   d. initializeLocalStream(videoEnabled: true)  ← Bob's camera/mic
   e. initPeerConnection()
   f. Add Bob's local tracks to peer connection
   g. Register onIceCandidate callback → writes Bob's ICE to Firestore
   h. listenForSignalling(callId, myUserId=Bob.id):
        → Watches for ICE candidates from Alice (senderId != Bob)
   i. listenForCallUpdates: watches for status: "ended"
   j. getCallOffer(callId):
        → Firestore: calls/{callId}/signalling where type=="offer" LIMIT 1
        → Returns RTCSessionDescription (Alice's SDP)
   k. setRemoteDescription(offer):
        → peerConnection.setRemoteDescription(offer)  ← REMOTE SDP SET
        → Flushes any queued ICE candidates
   l. createAnswer():
        → peerConnection.createAnswer()
        → peerConnection.setLocalDescription(answer)  ← BOB'S LOCAL SDP
   m. signallingService.sendCallAnswer(callId, calleeId=Bob.id, answer):
        → Firestore: calls/{callId}.status = "connecting"
        → Writes: calls/{callId}/signalling/{auto-id}
           { type:"answer", senderId: Bob.id, payload: { sdp, sdpType } }
   n. setUserInCall(Bob.id, true)
```

#### Phase E: ICE Negotiation & Connection Established

```
16. Alice's listenForSignalling fires (new doc, senderId != Alice):
    → type == "answer" → setRemoteDescription(bobsAnswer)
       → Alice's peerConnection now has both local + remote SDP
       → ICE candidate exchange begins on both sides
    → type == "ice-candidate" → addIceCandidate(candidate)
       (queued if remote description not yet set)

17. Both peers exchange ICE candidates via Firestore:
    Alice: STUN request → public IP → writes to Firestore
    Bob reads → addCandidate() → peerConnection finds a valid path
    (If behind NAT → TURN relay server used)

18. RTCIceConnectionState changes:
    → RTCIceConnectionStateConnected
    → CallRepository._setupWebRTCCallbacks fires:
       _callStatusController.add(CallStatus.connected)
    → CallBloc emits connected state
    → CallScreen starts duration timer
    → PipService.setInCall(true) (enables Android auto-PiP)

19. onTrack fires on both sides:
    → _remoteStream = event.streams[0]
    → _remoteStreamController.add(remoteStream)
    → CallBloc adds RemoteStreamReceived()
    → CallScreen renders remote video in RTCVideoRenderer
```

### 6. INCOMING CALL — Screen Flow Summary

```
Bob's Device:
  LobbyScreen (listenForCalls running)
       │ Firestore fires (ringing doc added)
       ▼
  IncomingCallReceived event → BLoC
       │
       ▼
  IncomingCallScreen  →  Accept button tapped
       │
       ▼
  PreCallScreen (incoming mode: incomingCall != null)
       │  SetCallJoining → Firestore status = "joining"
       │  Join Call tapped → AcceptCall event
       ▼
  CallScreen (full call)
```

### 7. In-Call Chat — DataChannel Flow

> **Key insight:** Chat messages travel directly P2P via WebRTC DataChannel — no Firestore involved!

```
Setup (inside WebRTCService.initPeerConnection):
  • Caller side: peerConnection.createDataChannel("chat", ordered, maxRetransmits=30)
  • Callee side: peerConnection.onDataChannel callback receives the same channel

Sending a message (ChatRepository.sendChatMessage):
  1. User types in ChatOverlay and presses send
  2. ChatBloc fires SendMessage event
  3. callRepository.sendChatMessage(text):
       → Creates ChatMessage { id, senderId, senderName, text, timestamp, isMe:true }
       → webRTCService.sendDataChannelMessage(jsonEncode(message.toJson()))
       → Sends RTCDataChannelMessage over P2P channel
       → Also adds to _chatMessageController stream (so UI shows it immediately)

Receiving a message:
  1. onDataChannelMessage callback fires on receiver's WebRTCService
  2. callRepository._setupWebRTCCallbacks:
       → Decodes JSON
       → If type == "mediaState": updates remote mute/camera state
       → Else: ChatMessage.fromJson(json, myUserId) → isMe = senderId == myUserId
       → _chatMessageController.add(chatMessage) → ChatBloc receives it
  3. ChatBloc state updates → ChatOverlay rebuilds with new message

Media State Sync (also via DataChannel):
  When Alice mutes/unmutes:
  → callRepository.toggleMute() → webRTCService.toggleMute()
  → _broadcastMediaState():
       sends JSON: { type:"mediaState", isMuted: true, isCameraOff: false }
  → Bob's onDataChannelMessage fires
  → _remoteMediaStateController fires
  → CallBloc adds RemoteMediaStateChanged(isMuted:true)
  → CallScreen shows "Muted" indicator overlay on remote video
```

### 8. BLoC State Machine — CallStatus Transitions

```
                    ┌─────────────────────────────────┐
                    │                                 │
                    ▼                                 │
                  IDLE ◄──────────────────────────────┤
                    │                                 │
         ┌──────────┴──────────┐                      │
         │                     │                      │
    (caller taps)         (callee gets         (decline/reset)
         │                Firestore event)            │
         ▼                     ▼                      │
  ringingOutgoing ────► ringingIncoming ──────────────►│
         │                     │                      │
    (callee answers)      (callee accepts)             │
         │                     │                      │
         ▼                     ▼                      │
       JOINING ──────► CONNECTING ◄───────────────────►│
                           │                          │
                    (ICE connected)              (ICE failed)
                           │                          │
                           ▼                          │
                       CONNECTED ───────────────► FAILED ──►│
                           │                          │
                    (ICE disconnects)           (timeout)    │
                           │                               │
                           ▼                               │
                     RECONNECTING ──────────────────────────►│
                           │                               │
                    (ICE reconnects)                        │
                           ▼                               │
                       CONNECTED ◄─────────────────────────►│
                           │                               │
                      (end call)                           │
                           ▼                               │
                        ENDED ──────────────────────────────►│
                           │                               │
                    (declined)                             │
                           ▼                               │
                       DECLINED ────────────────────────────┘
```

**Auto-transitions:** After `ended/failed/declined` the BLoC automatically resets to `idle` after 500ms via `ResetCallState` event.


## 📦 Showcase Scope & Learning Simplifications

As an educational demo repository, several features are simplified or simulated to focus on showing the core architectures cleanly:

- **Audio Level Meter (Native Bridge):** Designed to demonstrate how `EventChannel` streams data from Android host to Dart. Since WebRTC's native engine holds an exclusive hardware lock on the microphone device, opening a second parallel recording listener on the native thread would throw resource conflicts. To show the bridge functionality cleanly, the event stream uses a smooth, voice-cadence mathematical simulator.
- **User Authentication:** Simplified to a display name entry. Users enter any name to receive a local session ID (UUID), showcasing local storage persistence and lobby presence without the overhead of full authentication systems.

## 🏃 How to Run

1. **Pre-requisites:**
   - Flutter SDK (^3.11.0)
   - Two Android Emulators or physical devices.
   
2. **Setup:**
   - Run `flutter pub get`.
   - The project is pre-configured with a dummy Firebase project (`firebase_options.dart`). *If it throws permissions errors, replace the firebase config with your own project that has Firestore enabled (without strict security rules).*

3. **Running the App:**
   - Launch on Android Device 1: `flutter run -d <device1_id>`
   - Launch on Android Device 2: `flutter run -d <device2_id>`
   - Log in with different usernames on each device. Both users will appear in the lobby.
   - Tap the Video or Audio icon next to a user to start a call.

## 🛡 Taking it to Production

To scale this app for production, we would implement:
1. **TURN Servers:** The app uses Google's public STUN servers and a free metered TURN server. For production, a dedicated paid TURN server cluster (like Twilio Network Traversal or Coturn) is required to guarantee connections across strict symmetric NATs.
2. **Security Rules:** Secure the Firestore signalling subcollections to ensure users can only read/write ICE candidates and SDPs for calls they are explicitly a part of.
3. **FCM Push Notifications:** For a true background calling experience, we would integrate Firebase Cloud Messaging (FCM) high-priority data messages to wake up the app from a terminated state using CallKeep or similar native VoIP APIs.

## 🤖 AI Tool Usage Note

AI assistants were utilized to accelerate development and design phases:
- **Claude:** Assisted in designing core data structures, model schemas, and domain interfaces.
- **Stitched / Google:** Guided the visual layout, screen aesthetics, and UI components.
- **Antigravity:** Assisted in architecting workflows, synchronization diagrams, and documenting system data flows.

All final implementations, native Android platform channel logic, and WebRTC peer connection state handling were manually verified and polished to guarantee robustness.
