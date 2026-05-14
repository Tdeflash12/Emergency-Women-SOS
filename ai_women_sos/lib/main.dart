import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await SharedPreferences.getInstance();
  runApp(SafetySosApp(preferences: preferences));
}

class SafetySosApp extends StatelessWidget {
  const SafetySosApp({super.key, required this.preferences});

  final SharedPreferences preferences;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AI Emergency SOS',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF5B3FD6),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF7F8FC),
        fontFamily: 'Roboto',
      ),
      home: AppShell(preferences: preferences),
    );
  }
}

enum DangerStatus { safe, suspicious, danger }

enum SignalType {
  voice,
  motion,
  shake,
  keyword,
  manual,
  hidden,
  fakeCall,
  lowBattery,
}

class EmergencyContact {
  EmergencyContact({
    required this.name,
    required this.role,
    required this.phone,
    required this.icon,
    required this.color,
  });

  String name;
  String role;
  String phone;
  final IconData icon;
  final Color color;
}

class IncidentLog {
  IncidentLog({
    required this.time,
    required this.trigger,
    required this.score,
    required this.location,
    required this.actions,
  });

  final DateTime time;
  final String trigger;
  final int score;
  final String location;
  final List<String> actions;
}

class ChatMessage {
  ChatMessage({
    required this.text,
    required this.fromUser,
    required this.time,
    this.isAlert = false,
  });

  final String text;
  final bool fromUser;
  final DateTime time;
  final bool isAlert;
}

class AppState extends ChangeNotifier {
  AppState(this.preferences) {
    _loadSavedData();
  }

  final SharedPreferences preferences;
  bool monitoringActive = true;
  bool microphonePermission = true;
  bool locationPermission = true;
  bool cameraPermission = false;
  bool offlineMode = false;
  bool lowBatteryMode = false;
  bool evidenceRecording = false;
  bool authoritiesEnabled = true;
  bool hiddenSosEnabled = true;
  bool locationLoading = false;
  bool alertSending = false;
  int threshold = 70;
  int dangerScore = 14;
  String lastActivity = 'Background monitoring started';
  String latestSystemMessage = 'Ready';
  String currentLocation = '23.0225, 72.5714';
  DangerStatus status = DangerStatus.safe;

  final List<EmergencyContact> contacts = [
    EmergencyContact(
      name: 'Mother',
      role: 'Family',
      phone: '+91 98765 43210',
      icon: Icons.family_restroom,
      color: const Color(0xFF1565C0),
    ),
    EmergencyContact(
      name: 'Local Police',
      role: 'Authority',
      phone: '100',
      icon: Icons.local_police,
      color: const Color(0xFF2E7D32),
    ),
    EmergencyContact(
      name: 'Women Helpline',
      role: 'Helpline',
      phone: '1091',
      icon: Icons.support_agent,
      color: const Color(0xFFEF6C00),
    ),
  ];

  final List<IncidentLog> logs = [];
  final List<ChatMessage> chatMessages = [
    ChatMessage(
      text:
          'Hi, I am your AI safety assistant. Tell me what is happening, or tap a quick safety option below.',
      fromUser: false,
      time: DateTime.now(),
    ),
  ];

  String get mapsLink {
    final encodedLocation = Uri.encodeComponent(currentLocation);
    return 'https://www.google.com/maps/search/?api=1&query=$encodedLocation';
  }

  String get emergencyMessage {
    return 'EMERGENCY SOS: I may be in danger. My current location is $currentLocation. Map: $mapsLink. Danger score: $dangerScore%.';
  }

  String get statusLabel {
    switch (status) {
      case DangerStatus.safe:
        return 'Safe';
      case DangerStatus.suspicious:
        return 'Suspicious Activity';
      case DangerStatus.danger:
        return 'Danger Detected';
    }
  }

  Color get statusColor {
    switch (status) {
      case DangerStatus.safe:
        return const Color(0xFF138A43);
      case DangerStatus.suspicious:
        return const Color(0xFFD97904);
      case DangerStatus.danger:
        return const Color(0xFFC62828);
    }
  }

  void toggleMonitoring(bool value) {
    monitoringActive = value;
    lastActivity = value ? 'Monitoring resumed' : 'Monitoring paused';
    notifyListeners();
  }

  void setPermission(String permission, bool value) {
    switch (permission) {
      case 'microphone':
        microphonePermission = value;
        break;
      case 'location':
        locationPermission = value;
        break;
      case 'camera':
        cameraPermission = value;
        break;
    }
    notifyListeners();
  }

  void setThreshold(double value) {
    threshold = value.round();
    _refreshStatus();
    notifyListeners();
  }

  void setOfflineMode(bool value) {
    offlineMode = value;
    lastActivity =
        value ? 'Offline SMS alert mode enabled' : 'Online alert mode enabled';
    notifyListeners();
  }

  void setAuthoritiesEnabled(bool value) {
    authoritiesEnabled = value;
    notifyListeners();
  }

  void setHiddenSosEnabled(bool value) {
    hiddenSosEnabled = value;
    notifyListeners();
  }

  void simulateSignal(SignalType type) {
    final random = Random();
    final int increase;
    final String activity;
    switch (type) {
      case SignalType.voice:
        increase = 31 + random.nextInt(12);
        activity = 'Voice analysis found distress pattern';
        break;
      case SignalType.motion:
        increase = 24 + random.nextInt(15);
        activity = 'Sudden motion or fall detected';
        break;
      case SignalType.shake:
        increase = 35 + random.nextInt(18);
        activity = 'Aggressive shake pattern detected';
        break;
      case SignalType.keyword:
        increase = 41 + random.nextInt(16);
        activity = 'Emergency keyword detected';
        break;
      case SignalType.lowBattery:
        lowBatteryMode = true;
        increase = 12;
        activity = 'Low battery alert prepared';
        break;
      case SignalType.fakeCall:
        increase = 4;
        activity = 'Fake call escape screen opened';
        break;
      case SignalType.hidden:
      case SignalType.manual:
        increase = 100;
        activity = type == SignalType.hidden
            ? 'Hidden SOS trigger used'
            : 'Manual SOS button pressed';
        break;
    }

    dangerScore = min(100, dangerScore + increase);
    lastActivity = activity;
    _refreshStatus();

    if (dangerScore >= threshold ||
        type == SignalType.manual ||
        type == SignalType.hidden) {
      triggerEmergency(type);
    } else {
      notifyListeners();
    }
  }

  void coolDown() {
    dangerScore = max(0, dangerScore - 18);
    lowBatteryMode = false;
    lastActivity = 'System continued background monitoring';
    _refreshStatus();
    notifyListeners();
  }

  void triggerEmergency(SignalType type) {
    evidenceRecording = true;
    status = DangerStatus.danger;
    dangerScore = max(dangerScore, threshold);
    final actions = <String>[
      'GPS location requested',
      offlineMode ? 'SMS alert prepared' : 'Live location link prepared',
      'Emergency contacts notified',
      'Evidence recording started',
      if (authoritiesEnabled) 'Authorities alert prepared',
    ];

    logs.insert(
      0,
      IncidentLog(
        time: DateTime.now(),
        trigger: _triggerName(type),
        score: dangerScore,
        location: currentLocation,
        actions: actions,
      ),
    );
    lastActivity = 'Emergency workflow activated';
    latestSystemMessage =
        'SOS activated. Use SMS/Call buttons to contact help.';
    _saveLogs();
    notifyListeners();
    fetchLiveLocation();
  }

  void resolveEmergency() {
    evidenceRecording = false;
    dangerScore = 20;
    status = DangerStatus.safe;
    lastActivity = 'Emergency marked resolved';
    latestSystemMessage = 'Emergency marked resolved';
    notifyListeners();
  }

  Future<void> fetchLiveLocation() async {
    locationLoading = true;
    latestSystemMessage = 'Requesting location permission...';
    notifyListeners();

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        currentLocation = _mockLocation();
        latestSystemMessage =
            'Location service is off. Using demo location until GPS is enabled.';
        locationLoading = false;
        notifyListeners();
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        locationPermission = false;
        currentLocation = _mockLocation();
        latestSystemMessage =
            'Location permission denied. Enable it to use real GPS.';
        locationLoading = false;
        notifyListeners();
        return;
      }

      locationPermission = true;
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      currentLocation =
          '${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}';
      latestSystemMessage = 'Live GPS location updated';
      lastActivity = 'Live location fetched';
    } catch (_) {
      currentLocation = _mockLocation();
      latestSystemMessage =
          'Could not get real GPS here. Using demo location fallback.';
    }

    locationLoading = false;
    notifyListeners();
  }

  void addContact(EmergencyContact contact) {
    contacts.add(contact);
    _saveContacts();
    notifyListeners();
  }

  void updateContact(int index, String name, String role, String phone) {
    contacts[index].name = name;
    contacts[index].role = role;
    contacts[index].phone = phone;
    _saveContacts();
    notifyListeners();
  }

  void deleteContact(int index) {
    contacts.removeAt(index);
    _saveContacts();
    notifyListeners();
  }

  void clearLogs() {
    logs.clear();
    _saveLogs();
    latestSystemMessage = 'Incident logs cleared';
    notifyListeners();
  }

  Future<void> openMaps() async {
    final uri = Uri.parse(mapsLink);
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    latestSystemMessage =
        opened ? 'Opened current location in Maps' : 'Could not open Maps';
    notifyListeners();
  }

  Future<void> callPrimaryContact() async {
    if (contacts.isEmpty) {
      latestSystemMessage = 'Add an emergency contact first';
      notifyListeners();
      return;
    }
    final phone = contacts.first.phone.replaceAll(' ', '');
    final opened = await launchUrl(Uri.parse('tel:$phone'));
    latestSystemMessage = opened
        ? 'Opening phone dialer for ${contacts.first.name}'
        : 'Could not open dialer on this platform';
    notifyListeners();
  }

  Future<void> sendSmsAlert() async {
    if (contacts.isEmpty) {
      latestSystemMessage = 'Add an emergency contact first';
      notifyListeners();
      return;
    }

    alertSending = true;
    latestSystemMessage = 'Preparing SOS SMS...';
    notifyListeners();

    await fetchLiveLocation();
    final phone = contacts.first.phone.replaceAll(' ', '');
    final body = Uri.encodeComponent(emergencyMessage);
    final uri = Uri.parse('sms:$phone?body=$body');
    final opened = await launchUrl(uri);

    logs.insert(
      0,
      IncidentLog(
        time: DateTime.now(),
        trigger: 'Manual SMS alert',
        score: dangerScore,
        location: currentLocation,
        actions: [
          'SMS composer opened',
          'Location attached',
          'Primary contact selected',
        ],
      ),
    );
    _saveLogs();
    alertSending = false;
    latestSystemMessage = opened
        ? 'SMS composer opened for ${contacts.first.name}'
        : 'SMS is not available on this platform';
    notifyListeners();
  }

  void toggleEvidenceRecording() {
    evidenceRecording = !evidenceRecording;
    latestSystemMessage = evidenceRecording
        ? 'Evidence recording simulation started'
        : 'Evidence recording stopped';
    lastActivity = latestSystemMessage;
    notifyListeners();
  }

  void sendSafetyMessage(String message) {
    final cleanMessage = message.trim();
    if (cleanMessage.isEmpty) {
      return;
    }

    chatMessages.add(
      ChatMessage(text: cleanMessage, fromUser: true, time: DateTime.now()),
    );

    final risk = _chatRiskScore(cleanMessage);
    if (risk >= 85) {
      dangerScore = 100;
      lastActivity = 'AI chatbot detected urgent danger';
      chatMessages.add(
        ChatMessage(
          text:
              'This sounds urgent. I am starting SOS mode now, sharing your location, alerting contacts, and recording evidence in demo mode. Move to a lit public place if you can and call local emergency services.',
          fromUser: false,
          time: DateTime.now(),
          isAlert: true,
        ),
      );
      triggerEmergency(SignalType.keyword);
      return;
    }

    dangerScore = min(100, dangerScore + risk);
    _refreshStatus();
    chatMessages.add(
      ChatMessage(
        text: _safetyReply(cleanMessage, risk),
        fromUser: false,
        time: DateTime.now(),
        isAlert: risk >= 50,
      ),
    );
    lastActivity = risk >= 50
        ? 'AI chatbot found possible danger'
        : 'AI chatbot gave safety guidance';
    notifyListeners();
  }

  void _loadSavedData() {
    final savedContacts = preferences.getString('contacts');
    if (savedContacts != null) {
      final decoded = jsonDecode(savedContacts) as List<dynamic>;
      contacts
        ..clear()
        ..addAll(decoded.map((item) {
          final map = item as Map<String, dynamic>;
          return EmergencyContact(
            name: map['name'] as String,
            role: map['role'] as String,
            phone: map['phone'] as String,
            icon: Icons.person,
            color: Color(map['color'] as int),
          );
        }));
    }

    final savedLogs = preferences.getString('logs');
    if (savedLogs != null) {
      final decoded = jsonDecode(savedLogs) as List<dynamic>;
      logs
        ..clear()
        ..addAll(decoded.map((item) {
          final map = item as Map<String, dynamic>;
          return IncidentLog(
            time: DateTime.parse(map['time'] as String),
            trigger: map['trigger'] as String,
            score: map['score'] as int,
            location: map['location'] as String,
            actions: List<String>.from(map['actions'] as List<dynamic>),
          );
        }));
    }
  }

  void _saveContacts() {
    final encoded = contacts
        .map((contact) => {
              'name': contact.name,
              'role': contact.role,
              'phone': contact.phone,
              'color': contact.color.toARGB32(),
            })
        .toList();
    preferences.setString('contacts', jsonEncode(encoded));
  }

  void _saveLogs() {
    final encoded = logs
        .take(30)
        .map((log) => {
              'time': log.time.toIso8601String(),
              'trigger': log.trigger,
              'score': log.score,
              'location': log.location,
              'actions': log.actions,
            })
        .toList();
    preferences.setString('logs', jsonEncode(encoded));
  }

  void _refreshStatus() {
    if (dangerScore >= threshold) {
      status = DangerStatus.danger;
    } else if (dangerScore >= 40) {
      status = DangerStatus.suspicious;
    } else {
      status = DangerStatus.safe;
    }
  }

  int _chatRiskScore(String message) {
    final text = message.toLowerCase();
    final urgentWords = [
      'help',
      'attack',
      'attacking',
      'kidnap',
      'rape',
      'unsafe',
      'danger',
      'emergency',
      'save me',
      'he has weapon',
      'weapon',
      'following me',
      'chasing me',
      'stalking me',
    ];
    final concernWords = [
      'alone',
      'dark',
      'late',
      'scared',
      'afraid',
      'stalker',
      'follow',
      'harass',
      'taxi',
      'cab',
      'bus',
      'stranger',
      'lost',
    ];

    if (urgentWords.any(text.contains)) {
      return 90;
    }
    if (concernWords.any(text.contains)) {
      return 45;
    }
    return 6;
  }

  String _safetyReply(String message, int risk) {
    final text = message.toLowerCase();
    if (risk >= 50) {
      return 'I detected possible danger. Keep the phone unlocked, move toward people or a shop, avoid isolated routes, and use SOS if the risk increases. I can trigger emergency mode if you type "help" or press SOS.';
    }
    if (text.contains('taxi') ||
        text.contains('cab') ||
        text.contains('auto')) {
      return 'For ride safety: share your live location, sit near an exit, verify the number plate, call a trusted contact on speaker, and use SOS if the route changes unexpectedly.';
    }
    if (text.contains('home') || text.contains('walking')) {
      return 'For walking home: choose bright roads, avoid headphones, keep one contact informed, and keep the SOS button ready until you reach safely.';
    }
    if (text.contains('fake call')) {
      return 'Use Fake Call from the home screen to create an exit excuse. If the situation becomes unsafe, press SOS immediately.';
    }
    if (text.contains('contact') || text.contains('family')) {
      return 'Add at least two trusted contacts. In emergency mode this demo sends alerts to family, helpline, and local authority receivers.';
    }
    return 'I can help with safe travel, suspicious people, fake call escape, emergency contacts, and SOS decisions. Tell me your situation in one sentence.';
  }

  String _mockLocation() {
    final random = Random();
    final lat = 23.0225 + (random.nextDouble() - 0.5) / 100;
    final lng = 72.5714 + (random.nextDouble() - 0.5) / 100;
    return '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
  }

  String _triggerName(SignalType type) {
    switch (type) {
      case SignalType.voice:
        return 'Voice distress';
      case SignalType.motion:
        return 'Motion detection';
      case SignalType.shake:
        return 'Shake detection';
      case SignalType.keyword:
        return 'Keyword detection';
      case SignalType.manual:
        return 'Manual SOS';
      case SignalType.hidden:
        return 'Hidden SOS';
      case SignalType.fakeCall:
        return 'Fake call';
      case SignalType.lowBattery:
        return 'Low battery';
    }
  }
}

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.preferences});

  final SharedPreferences preferences;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  late final AppState appState = AppState(widget.preferences);
  int pageIndex = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardScreen(appState: appState, onOpenPage: _openPage),
      MonitoringScreen(appState: appState),
      SafetyChatScreen(appState: appState),
      ContactsScreen(appState: appState),
      LogsScreen(appState: appState),
      SettingsScreen(appState: appState),
    ];

    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        return Scaffold(
          body: SafeArea(child: pages[pageIndex]),
          bottomNavigationBar: NavigationBar(
            selectedIndex: pageIndex,
            onDestinationSelected: (index) => setState(() => pageIndex = index),
            destinations: const [
              NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined),
                  selectedIcon: Icon(Icons.dashboard),
                  label: 'Home'),
              NavigationDestination(
                  icon: Icon(Icons.sensors_outlined),
                  selectedIcon: Icon(Icons.sensors),
                  label: 'Monitor'),
              NavigationDestination(
                  icon: Icon(Icons.smart_toy_outlined),
                  selectedIcon: Icon(Icons.smart_toy),
                  label: 'AI Chat'),
              NavigationDestination(
                  icon: Icon(Icons.contacts_outlined),
                  selectedIcon: Icon(Icons.contacts),
                  label: 'Contacts'),
              NavigationDestination(
                  icon: Icon(Icons.history_outlined),
                  selectedIcon: Icon(Icons.history),
                  label: 'Logs'),
              NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings),
                  label: 'Settings'),
            ],
          ),
        );
      },
    );
  }

  void _openPage(int index) {
    setState(() => pageIndex = index);
  }
}

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.appState,
    required this.onOpenPage,
  });

  final AppState appState;
  final ValueChanged<int> onOpenPage;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      children: [
        _Header(appState: appState),
        const SizedBox(height: 18),
        _StatusPanel(appState: appState),
        const SizedBox(height: 18),
        _SosButton(appState: appState),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: Icons.sensors,
                label: 'Monitoring',
                color: const Color(0xFF5B3FD6),
                onTap: () => onOpenPage(1),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickAction(
                icon: Icons.person_add_alt_1,
                label: 'Contacts',
                color: const Color(0xFF1565C0),
                onTap: () => onOpenPage(3),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: Icons.smart_toy,
                label: 'AI Safety Chat',
                color: const Color(0xFF5B3FD6),
                onTap: () => onOpenPage(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickAction(
                icon: Icons.history,
                label: 'Incident Logs',
                color: const Color(0xFFD97904),
                onTap: () => onOpenPage(4),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _QuickAction(
                icon: Icons.phone_in_talk,
                label: 'Fake Call',
                color: const Color(0xFF138A43),
                onTap: () => _showFakeCall(context),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _QuickAction(
                icon: Icons.lock,
                label: 'Hidden SOS',
                color: const Color(0xFFC62828),
                onTap: () => appState.simulateSignal(SignalType.hidden),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        _SectionTitle(title: 'Emergency Flow', action: 'Demo'),
        const SizedBox(height: 10),
        _FlowStrip(appState: appState),
        const SizedBox(height: 18),
        _FunctionalActionsPanel(appState: appState),
      ],
    );
  }

  void _showFakeCall(BuildContext context) {
    appState.simulateSignal(SignalType.fakeCall);
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 34,
              backgroundColor: const Color(0xFF138A43).withValues(alpha: 0.12),
              child: const Icon(Icons.phone_in_talk,
                  color: Color(0xFF138A43), size: 34),
            ),
            const SizedBox(height: 14),
            const Text('Incoming Call',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('Mom calling...',
                style: TextStyle(color: Color(0xFF5F6472))),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.call_end),
              label: const Text('End Fake Call'),
            ),
          ],
        ),
      ),
    );
  }
}

class MonitoringScreen extends StatelessWidget {
  const MonitoringScreen({super.key, required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      children: [
        _PageTitle(
          title: 'Input Monitoring',
          subtitle:
              'Simulate AI inputs from voice, motion, shake, and keywords.',
          icon: Icons.sensors,
        ),
        const SizedBox(height: 16),
        _MonitoringToggle(appState: appState),
        const SizedBox(height: 16),
        _SignalCard(
          title: 'Voice Analysis',
          subtitle: 'Detects screams, crying, and distress words.',
          icon: Icons.mic,
          color: const Color(0xFF1976D2),
          enabled: appState.monitoringActive && appState.microphonePermission,
          onTap: () => appState.simulateSignal(SignalType.voice),
        ),
        _SignalCard(
          title: 'Motion Detection',
          subtitle: 'Detects sudden movement, falls, or running.',
          icon: Icons.directions_run,
          color: const Color(0xFF20A857),
          enabled: appState.monitoringActive,
          onTap: () => appState.simulateSignal(SignalType.motion),
        ),
        _SignalCard(
          title: 'Shake Detection',
          subtitle: 'Detects aggressive phone shaking patterns.',
          icon: Icons.vibration,
          color: const Color(0xFFD97904),
          enabled: appState.monitoringActive,
          onTap: () => appState.simulateSignal(SignalType.shake),
        ),
        _SignalCard(
          title: 'Keyword Detection',
          subtitle: 'Detects explicit or hidden emergency keywords.',
          icon: Icons.text_fields,
          color: const Color(0xFFE53935),
          enabled: appState.monitoringActive,
          onTap: () => appState.simulateSignal(SignalType.keyword),
        ),
        const SizedBox(height: 10),
        _AiEnginePanel(appState: appState),
      ],
    );
  }
}

class SafetyChatScreen extends StatefulWidget {
  const SafetyChatScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<SafetyChatScreen> createState() => _SafetyChatScreenState();
}

class _SafetyChatScreenState extends State<SafetyChatScreen> {
  final TextEditingController messageController = TextEditingController();
  final ScrollController scrollController = ScrollController();

  @override
  void dispose() {
    messageController.dispose();
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
          child: _PageTitle(
            title: 'AI Safety Chat',
            subtitle:
                'Private guidance that can trigger SOS when danger is detected.',
            icon: Icons.smart_toy,
            trailing: IconButton.filled(
              onPressed: () =>
                  widget.appState.simulateSignal(SignalType.manual),
              icon: const Icon(Icons.sos),
              tooltip: 'Trigger SOS',
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: _ChatSafetyPanel(appState: widget.appState),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 42,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            scrollDirection: Axis.horizontal,
            children: [
              _PromptChip(
                  label: 'I feel unsafe',
                  onTap: () =>
                      _sendPreset('I feel unsafe and someone is following me')),
              _PromptChip(
                  label: 'Taxi safety',
                  onTap: () =>
                      _sendPreset('I am in a taxi and want safety tips')),
              _PromptChip(
                  label: 'Fake call',
                  onTap: () => _sendPreset('How can I use fake call safely?')),
              _PromptChip(
                  label: 'Help now',
                  onTap: () => _sendPreset('Help, this is an emergency')),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
            itemCount: widget.appState.chatMessages.length,
            itemBuilder: (context, index) {
              final message = widget.appState.chatMessages[index];
              return _ChatBubble(message: message);
            },
          ),
        ),
        _ChatComposer(
          controller: messageController,
          onSend: _sendTypedMessage,
        ),
      ],
    );
  }

  void _sendPreset(String text) {
    messageController.text = text;
    _sendTypedMessage();
  }

  void _sendTypedMessage() {
    final text = messageController.text;
    widget.appState.sendSafetyMessage(text);
    messageController.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }
}

class _ChatSafetyPanel extends StatelessWidget {
  const _ChatSafetyPanel({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: appState.statusColor.withValues(alpha: 0.12),
            child: Icon(Icons.shield, color: appState.statusColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(appState.statusLabel,
                    style: const TextStyle(fontWeight: FontWeight.w900)),
                Text('AI danger score: ${appState.dangerScore}%'),
              ],
            ),
          ),
          _Badge(
              text: appState.evidenceRecording ? 'Recording' : 'Private',
              color: appState.statusColor),
        ],
      ),
    );
  }
}

class _PromptChip extends StatelessWidget {
  const _PromptChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        avatar: const Icon(Icons.bolt, size: 18),
        label: Text(label),
        onPressed: onTap,
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final alignment =
        message.fromUser ? Alignment.centerRight : Alignment.centerLeft;
    final bubbleColor = message.fromUser
        ? const Color(0xFF5B3FD6)
        : message.isAlert
            ? const Color(0xFFFFF1F0)
            : Colors.white;
    final textColor = message.fromUser ? Colors.white : const Color(0xFF171A21);
    final borderColor =
        message.isAlert ? const Color(0xFFC62828) : const Color(0xFFE7E9F2);

    return Align(
      alignment: alignment,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 310),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: message.fromUser ? Colors.transparent : borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Text(
          message.text,
          style: TextStyle(
              color: textColor,
              height: 1.35,
              fontWeight: message.isAlert ? FontWeight.w700 : FontWeight.w500),
        ),
      ),
    );
  }
}

class _ChatComposer extends StatelessWidget {
  const _ChatComposer({
    required this.controller,
    required this.onSend,
  });

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE7E9F2))),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: controller,
              minLines: 1,
              maxLines: 3,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              decoration: InputDecoration(
                hintText: 'Tell the AI what is happening...',
                filled: true,
                fillColor: const Color(0xFFF7F8FC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(18),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          IconButton.filled(
            onPressed: onSend,
            icon: const Icon(Icons.send),
            tooltip: 'Send message',
          ),
        ],
      ),
    );
  }
}

class ContactsScreen extends StatelessWidget {
  const ContactsScreen({super.key, required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      children: [
        _PageTitle(
          title: 'Receivers',
          subtitle: 'Family, friends, police, hospital, and helpline contacts.',
          icon: Icons.contacts,
          trailing: IconButton.filled(
            onPressed: () => _openContactDialog(context),
            icon: const Icon(Icons.add),
            tooltip: 'Add contact',
          ),
        ),
        const SizedBox(height: 16),
        ...List.generate(appState.contacts.length, (index) {
          final contact = appState.contacts[index];
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: _cardDecoration(),
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: contact.color.withValues(alpha: 0.12),
                child: Icon(contact.icon, color: contact.color),
              ),
              title: Text(contact.name,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${contact.role} - ${contact.phone}'),
              trailing: PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    _openContactDialog(context, index: index);
                  } else {
                    appState.deleteContact(index);
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  void _openContactDialog(BuildContext context, {int? index}) {
    final contact = index == null ? null : appState.contacts[index];
    final nameController = TextEditingController(text: contact?.name ?? '');
    final roleController = TextEditingController(text: contact?.role ?? '');
    final phoneController = TextEditingController(text: contact?.phone ?? '');

    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(index == null ? 'Add Contact' : 'Edit Contact'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Name')),
            TextField(
                controller: roleController,
                decoration: const InputDecoration(labelText: 'Role')),
            TextField(
                controller: phoneController,
                decoration: const InputDecoration(labelText: 'Phone')),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final name = nameController.text.trim();
              final role = roleController.text.trim();
              final phone = phoneController.text.trim();
              if (name.isEmpty || phone.isEmpty) {
                return;
              }
              if (index == null) {
                appState.addContact(
                  EmergencyContact(
                    name: name,
                    role: role.isEmpty ? 'Emergency Contact' : role,
                    phone: phone,
                    icon: Icons.person,
                    color: const Color(0xFF5B3FD6),
                  ),
                );
              } else {
                appState.updateContact(index, name,
                    role.isEmpty ? 'Emergency Contact' : role, phone);
              }
              Navigator.pop(context);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class LogsScreen extends StatelessWidget {
  const LogsScreen({super.key, required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      children: [
        _PageTitle(
          title: 'Incident Logs',
          subtitle: 'Emergency history and actions performed.',
          icon: Icons.history,
          trailing: appState.logs.isEmpty
              ? null
              : IconButton.filledTonal(
                  onPressed: appState.clearLogs,
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Clear logs',
                ),
        ),
        const SizedBox(height: 16),
        if (appState.logs.isEmpty)
          _EmptyState(
            icon: Icons.verified_user_outlined,
            title: 'No incidents recorded',
            subtitle:
                'Emergency events will appear here with time, score, location, and actions.',
          )
        else
          ...appState.logs.map((log) => _LogCard(log: log)),
      ],
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 24),
      children: [
        _PageTitle(
          title: 'Settings',
          subtitle: 'Control permissions, privacy, and alert behavior.',
          icon: Icons.settings,
        ),
        const SizedBox(height: 16),
        _SettingsGroup(
          title: 'Privacy Permissions',
          children: [
            SwitchListTile(
              value: appState.locationPermission,
              onChanged: (value) => appState.setPermission('location', value),
              title: const Text('Location access'),
              subtitle:
                  const Text('Used to share GPS location during emergency.'),
            ),
            SwitchListTile(
              value: appState.microphonePermission,
              onChanged: (value) => appState.setPermission('microphone', value),
              title: const Text('Microphone access'),
              subtitle:
                  const Text('Used only for demo voice distress analysis.'),
            ),
            SwitchListTile(
              value: appState.cameraPermission,
              onChanged: (value) => appState.setPermission('camera', value),
              title: const Text('Camera access'),
              subtitle: const Text('Used when evidence recording is enabled.'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _SettingsGroup(
          title: 'AI Emergency Logic',
          children: [
            ListTile(
              title: Text('Danger threshold: ${appState.threshold}'),
              subtitle: Slider(
                value: appState.threshold.toDouble(),
                min: 40,
                max: 95,
                divisions: 11,
                label: '${appState.threshold}',
                onChanged: appState.setThreshold,
              ),
            ),
            SwitchListTile(
              value: appState.authoritiesEnabled,
              onChanged: appState.setAuthoritiesEnabled,
              title: const Text('Alert authorities'),
              subtitle: const Text(
                  'Prepare police control room alert in emergency mode.'),
            ),
            SwitchListTile(
              value: appState.hiddenSosEnabled,
              onChanged: appState.setHiddenSosEnabled,
              title: const Text('Hidden SOS trigger'),
              subtitle:
                  const Text('Allows secret trigger from the home screen.'),
            ),
            SwitchListTile(
              value: appState.offlineMode,
              onChanged: appState.setOfflineMode,
              title: const Text('Offline SMS mode'),
              subtitle: const Text(
                  'Simulates SMS alert when internet is unavailable.'),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _SettingsGroup(
          title: 'Demo Tools',
          children: [
            ListTile(
              leading: const Icon(Icons.battery_alert),
              title: const Text('Simulate low battery alert'),
              subtitle:
                  const Text('Adds a small warning signal to the AI engine.'),
              onTap: () => appState.simulateSignal(SignalType.lowBattery),
            ),
            ListTile(
              leading: const Icon(Icons.refresh),
              title: const Text('Cool down danger score'),
              subtitle:
                  const Text('Returns the system toward normal monitoring.'),
              onTap: appState.coolDown,
            ),
          ],
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: const Color(0xFFC62828).withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Icon(Icons.emergency_share,
              color: Color(0xFFC62828), size: 30),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('AI Emergency SOS',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900)),
              SizedBox(height: 2),
              Text('Women safety monitoring',
                  style: TextStyle(color: Color(0xFF5F6472))),
            ],
          ),
        ),
        Switch(
          value: appState.monitoringActive,
          onChanged: appState.toggleMonitoring,
        ),
      ],
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: appState.statusColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: appState.statusColor.withValues(alpha: 0.22),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                appState.status == DangerStatus.danger
                    ? Icons.warning_amber_rounded
                    : Icons.shield,
                color: Colors.white,
                size: 30,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  appState.statusLabel,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900),
                ),
              ),
              Text(
                '${appState.dangerScore}%',
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w900),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: appState.dangerScore / 100,
              minHeight: 10,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            appState.lastActivity,
            style: TextStyle(
                color: Colors.white.withValues(alpha: 0.92),
                fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _SosButton extends StatelessWidget {
  const _SosButton({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onLongPress: appState.hiddenSosEnabled
          ? () => appState.simulateSignal(SignalType.hidden)
          : null,
      child: FilledButton(
        onPressed: () => appState.simulateSignal(SignalType.manual),
        style: FilledButton.styleFrom(
          backgroundColor: const Color(0xFFC62828),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 24),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.sos, size: 32),
            SizedBox(width: 12),
            Text('Emergency SOS',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: _cardDecoration(),
          child: Column(
            children: [
              Icon(icon, color: color, size: 28),
              const SizedBox(height: 8),
              Text(label,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
            ],
          ),
        ),
      ),
    );
  }
}

class _FlowStrip extends StatelessWidget {
  const _FlowStrip({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    final steps = [
      _FlowStep(Icons.my_location, 'Get GPS', appState.locationPermission),
      _FlowStep(Icons.near_me, 'Share Link', !appState.offlineMode),
      _FlowStep(Icons.notifications_active, 'Send Alerts', true),
      _FlowStep(Icons.videocam, 'Record', appState.evidenceRecording),
      _FlowStep(Icons.local_police, 'Authority', appState.authoritiesEnabled),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _cardDecoration(),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (int i = 0; i < steps.length; i++) ...[
              _MiniFlowCard(step: steps[i]),
              if (i != steps.length - 1)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.arrow_forward,
                      size: 18, color: Color(0xFF8A90A0)),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FlowStep {
  _FlowStep(this.icon, this.label, this.active);

  final IconData icon;
  final String label;
  final bool active;
}

class _MiniFlowCard extends StatelessWidget {
  const _MiniFlowCard({required this.step});

  final _FlowStep step;

  @override
  Widget build(BuildContext context) {
    final color =
        step.active ? const Color(0xFF5B3FD6) : const Color(0xFF8A90A0);
    return SizedBox(
      width: 78,
      child: Column(
        children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: 0.10),
            child: Icon(step.icon, color: color),
          ),
          const SizedBox(height: 8),
          Text(step.label,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _FunctionalActionsPanel extends StatelessWidget {
  const _FunctionalActionsPanel({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bolt, color: Color(0xFF5B3FD6)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Working Actions',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
              ),
              _Badge(
                text: appState.locationLoading || appState.alertSending
                    ? 'Running'
                    : 'Ready',
                color: appState.statusColor,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            appState.latestSystemMessage,
            style: const TextStyle(
              color: Color(0xFF5F6472),
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          SelectableText(
            'Location: ${appState.currentLocation}',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _ActionPill(
                icon: Icons.my_location,
                label: appState.locationLoading ? 'Fetching GPS' : 'Get GPS',
                onTap: appState.locationLoading
                    ? null
                    : appState.fetchLiveLocation,
              ),
              _ActionPill(
                icon: Icons.map,
                label: 'Open Maps',
                onTap: appState.openMaps,
              ),
              _ActionPill(
                icon: Icons.sms,
                label: appState.alertSending ? 'Preparing SMS' : 'SMS Alert',
                onTap: appState.alertSending ? null : appState.sendSmsAlert,
              ),
              _ActionPill(
                icon: Icons.call,
                label: 'Call Contact',
                onTap: appState.callPrimaryContact,
              ),
              _ActionPill(
                icon: appState.evidenceRecording ? Icons.stop : Icons.videocam,
                label: appState.evidenceRecording ? 'Stop Evidence' : 'Record',
                onTap: appState.toggleEvidenceRecording,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: onTap,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}

class _MonitoringToggle extends StatelessWidget {
  const _MonitoringToggle({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _cardDecoration(),
      child: SwitchListTile(
        value: appState.monitoringActive,
        onChanged: appState.toggleMonitoring,
        secondary: Icon(
          appState.monitoringActive
              ? Icons.play_circle_fill
              : Icons.pause_circle_filled,
          color: appState.monitoringActive
              ? const Color(0xFF138A43)
              : const Color(0xFFD97904),
        ),
        title: Text(
          appState.monitoringActive ? 'Monitoring Active' : 'Monitoring Paused',
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        subtitle:
            const Text('The app runs in the background for safety signals.'),
      ),
    );
  }
}

class _SignalCard extends StatelessWidget {
  const _SignalCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.enabled,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: _cardDecoration(),
      child: ListTile(
        enabled: enabled,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        leading: CircleAvatar(
          radius: 25,
          backgroundColor: color.withValues(alpha: enabled ? 0.12 : 0.05),
          child: Icon(icon, color: enabled ? color : const Color(0xFF8A90A0)),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w900)),
        subtitle: Text(subtitle),
        trailing: FilledButton.tonal(
          onPressed: enabled ? onTap : null,
          child: const Text('Test'),
        ),
      ),
    );
  }
}

class _AiEnginePanel extends StatelessWidget {
  const _AiEnginePanel({required this.appState});

  final AppState appState;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFF5B3FD6).withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.psychology,
                    color: Color(0xFF5B3FD6), size: 28),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text('AI Analysis Engine',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
              'Processes all input signals and calculates a danger score against threshold ${appState.threshold}.'),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: appState.coolDown,
                  icon: const Icon(Icons.autorenew),
                  label: const Text('Continue'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: appState.status == DangerStatus.danger
                      ? appState.resolveEmergency
                      : null,
                  icon: const Icon(Icons.check_circle),
                  label: const Text('Resolve'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard({required this.log});

  final IncidentLog log;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.report, color: Color(0xFFC62828)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(log.trigger,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w900)),
              ),
              _Badge(text: '${log.score}%', color: const Color(0xFFC62828)),
            ],
          ),
          const SizedBox(height: 8),
          Text(_formatDate(log.time),
              style: const TextStyle(color: Color(0xFF5F6472))),
          const SizedBox(height: 8),
          Text('Location: ${log.location}',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: log.actions
                .map((action) =>
                    _Badge(text: action, color: const Color(0xFF5B3FD6)))
                .toList(),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '${time.day}/${time.month}/${time.year} at $hour:$minute';
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: _cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 2),
            child: Text(title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          ),
          ...children,
        ],
      ),
    );
  }
}

class _PageTitle extends StatelessWidget {
  const _PageTitle({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: const Color(0xFF5B3FD6).withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Icon(icon, color: const Color(0xFF5B3FD6)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(color: Color(0xFF5F6472))),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.action});

  final String title;
  final String action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
        const Spacer(),
        _Badge(text: action, color: const Color(0xFF5B3FD6)),
      ],
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style:
            TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Icon(icon, size: 46, color: const Color(0xFF5B3FD6)),
          const SizedBox(height: 12),
          Text(title,
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(height: 6),
          Text(subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF5F6472))),
        ],
      ),
    );
  }
}

BoxDecoration _cardDecoration() {
  return BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: const Color(0xFFE7E9F2)),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: 0.04),
        blurRadius: 18,
        offset: const Offset(0, 8),
      ),
    ],
  );
}
