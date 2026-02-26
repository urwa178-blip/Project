import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const MaterialApp(
      home: SplashScreen(),
      debugShowCheckedModeBanner: false,
    ));

// --- 0. SPLASH SCREEN ---
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override State<SplashScreen> createState() => _SplashScreenState();
}
class _SplashScreenState extends State<SplashScreen> {
  @override void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const LoginScreen()));
    });
  }
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white, 
    body: Center(child: Container(padding: const EdgeInsets.all(40), child: Hero(tag: 'logo', child: Image.asset('assets/splash_logo.png', width: 280, fit: BoxFit.contain, errorBuilder: (c,e,s) => const Icon(Icons.school, size: 100, color: Color(0xFF1A237E)))))),
  );
}

// --- 1. LOGIN SCREEN ---
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override State<LoginScreen> createState() => _LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passController = TextEditingController();
  bool isLoading = false;

  Future<void> loginUser() async {
    if (_emailController.text.isEmpty || _passController.text.isEmpty) return;
    setState(() => isLoading = true);
    final prefs = await SharedPreferences.getInstance();
    try {
      final response = await http.post(Uri.parse("https://bgnu.space/api/submit_login"), body: {"username": _emailController.text, "password": _passController.text}); 
      if (response.statusCode == 200) {
        await prefs.setString('evaluator_id', _emailController.text); 
        try {
          final studentRes = await http.get(Uri.parse("https://bgnu.space/api/student_data"));
          if (studentRes.statusCode == 200) {
            await prefs.setString('offline_students', studentRes.body);
          }
        } catch (_) {}
        if (!mounted) return;
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const TopicListScreen()));
      }
    } catch (e) {
      if (prefs.getString('evaluator_id') == _emailController.text) Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const TopicListScreen()));
    } finally { setState(() => isLoading = false); }
  }

  @override Widget build(BuildContext context) => Scaffold(
    body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(30), child: Column(children: [
      const Icon(Icons.account_circle, size: 100, color: Color(0xFF1A237E)),
      const SizedBox(height: 20),
      const Text("LOGIN", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF1A237E))),
      const SizedBox(height: 40),
      TextField(controller: _emailController, decoration: const InputDecoration(labelText: "Email", border: OutlineInputBorder())),
      const SizedBox(height: 20),
      TextField(controller: _passController, obscureText: true, decoration: const InputDecoration(labelText: "Password", border: OutlineInputBorder())),
      const SizedBox(height: 40),
      isLoading ? const CircularProgressIndicator() : ElevatedButton(style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 55), backgroundColor: const Color(0xFF1A237E)), onPressed: loginUser, child: const Text("LOGIN", style: TextStyle(color: Colors.white))),
    ]))),
  );
}

// --- 2. DASHBOARD ---
class TopicListScreen extends StatefulWidget {
  const TopicListScreen({super.key});
  @override State<TopicListScreen> createState() => _TopicListScreenState();
}

class _TopicListScreenState extends State<TopicListScreen> {
  List topics = [];
  int offlineCount = 0; 
  bool isLoading = true;
  String userEmail = "";

  @override void initState() { super.initState(); fetchInitialData(); _loadUserInfo(); }

  Future<void> _loadUserInfo() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> logs = prefs.getStringList('offline_evaluations') ?? [];
    setState(() { offlineCount = logs.length; userEmail = prefs.getString('evaluator_id') ?? "Guest"; });
  }

  Future<void> fetchInitialData() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final res = await http.get(Uri.parse("https://buildshere.cc/api/get_data.php")).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) {
        await prefs.setString('offline_topics', res.body);
        _parseData(res.body);
      }
    } catch (e) { 
      String? cached = prefs.getString('offline_topics');
      if (cached != null) { _parseData(cached); } else { setState(() => isLoading = false); }
    }
  }

  void _parseData(String body) {
    try {
      final decoded = json.decode(body);
      setState(() {
        if (decoded is List) {
          topics = decoded;
        } else if (decoded is Map) topics = decoded['topics'] ?? decoded['data'] ?? [];
        isLoading = false;
      });
    } catch (e) { setState(() => isLoading = false); }
  }

  // UPDATED DIALOG WITH MARKS FORMATTING
  void _showCreateDialog() {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final customAttrCtrl = TextEditingController(); 
    List<String> selectedAttrs = ['Presentation/10', 'Concepts/10'];
    List<String> allOptions = ['Presentation/10', 'Concepts/10', 'Wardrobe/5', 'Confidence/10', 'UI_UX/10', 'Completion/10', 'Triangle/5'];
    bool isSaving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          title: const Text("Create New Assessment"),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: "Topic Name")),
                TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: "Access Code")),
                const SizedBox(height: 15),
                const Align(alignment: Alignment.centerLeft, child: Text("Attributes Selection (Name/Max):", style: TextStyle(fontWeight: FontWeight.bold))),
                const Divider(),
                ...allOptions.map((attr) => CheckboxListTile(
                  title: Text(attr),
                  dense: true,
                  value: selectedAttrs.contains(attr),
                  onChanged: (val) {
                    setDialogState(() { if (val!) {
                      selectedAttrs.add(attr);
                    } else {
                      selectedAttrs.remove(attr);
                    } });
                  },
                )),
                const Divider(),
                Row(children: [
                  Expanded(child: TextField(controller: customAttrCtrl, decoration: const InputDecoration(hintText: "e.g. Viva/10", isDense: true))),
                  IconButton(icon: const Icon(Icons.add_circle, color: Colors.green), onPressed: () {
                    if (customAttrCtrl.text.contains('/')) {
                      String newAttr = customAttrCtrl.text.trim();
                      setDialogState(() { 
                        if (!allOptions.contains(newAttr)) {
                          allOptions.add(newAttr);
                          selectedAttrs.add(newAttr);
                        }
                        customAttrCtrl.clear(); 
                      });
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Use Format: Name/Total (e.g. Viva/10)")));
                    }
                  }),
                ]),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: isSaving ? null : () => Navigator.pop(context), child: const Text("CANCEL")),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1A237E)), 
              onPressed: isSaving ? null : () async {
                if (nameCtrl.text.isEmpty || selectedAttrs.isEmpty) return;
                setDialogState(() => isSaving = true);
                try {
                  await http.post(
                    Uri.parse("https://buildshere.cc/api/create_topic.php"), 
                    body: {
                      "topic_name": nameCtrl.text.trim(), 
                      "access_code": codeCtrl.text.trim(), 
                      "attributes": json.encode(selectedAttrs) 
                    }
                  ).timeout(const Duration(seconds: 10));

                  if (!mounted) return;
                  Navigator.pop(context);
                  fetchInitialData();
                } catch (e) {
                  if (!mounted) return;
                  Navigator.pop(context);
                }
              }, 
              child: isSaving 
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) 
                : const Text("CREATE", style: TextStyle(color: Colors.white))
            )
          ],
        ),
      ),
    );
  }

  void _verifyAndStart(String topicName) {
    final idController = TextEditingController();
    String foundCode = "ppt1506"; 
    for (var t in topics) { if (t['topic_name'] == topicName) { foundCode = (t['access_code'] ?? "ppt1506").toString(); break; } }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Verify Access"),
        content: TextField(controller: idController, decoration: const InputDecoration(hintText: "Enter Code", border: OutlineInputBorder())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("CANCEL")),
          ElevatedButton(onPressed: () {
            if (idController.text.trim().toLowerCase() == foundCode.toLowerCase() || idController.text == "ppt1506") {
              Navigator.pop(ctx);
              Navigator.push(context, MaterialPageRoute(builder: (context) => EvaluationForm(topic: topicName))).then((_) => _loadUserInfo());
            }
          }, child: const Text("VERIFY"))
        ],
      ),
    );
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text("Academic Portal"), backgroundColor: const Color(0xFF1A237E), foregroundColor: Colors.white, actions: [
      IconButton(icon: Stack(children: [const Icon(Icons.cloud_upload_outlined, size: 28), if (offlineCount > 0) Positioned(right: 0, child: CircleAvatar(radius: 7, backgroundColor: Colors.red, child: Text("$offlineCount", style: const TextStyle(fontSize: 8, color: Colors.white))))]), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => const SyncReviewScreen())).then((_) => _loadUserInfo()))
    ]),
    body: isLoading ? const Center(child: CircularProgressIndicator()) : Column(children: [
      Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 25), decoration: const BoxDecoration(color: Color(0xFFF1F3F4)),
        child: Row(children: [
          const CircleAvatar(radius: 25, backgroundColor: Color(0xFF1A237E), child: Icon(Icons.person, color: Colors.white)),
          const SizedBox(width: 20),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [ const Text("Evaluator", style: TextStyle(fontSize: 20, fontWeight: FontWeight.w500)), Text(userEmail, style: const TextStyle(fontSize: 14, color: Colors.black54)) ])
        ])),
      Expanded(child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10), itemCount: topics.length, separatorBuilder: (c, i) => const SizedBox(height: 5),
        itemBuilder: (c, i) => Card(
          elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: Colors.grey.shade300)),
          child: ListTile(
            title: Text(topics[i]['topic_name'] ?? "", style: const TextStyle(fontWeight: FontWeight.bold)),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(icon: const Icon(Icons.bar_chart_rounded, color: Colors.blueGrey), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (c) => ReportPage(topicName: topics[i]['topic_name'])))),
              ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1A237E)), onPressed: () => _verifyAndStart(topics[i]['topic_name']), child: const Text("START", style: TextStyle(color: Colors.white))),
            ]),
          ),
        ),
      ))
    ]),
    floatingActionButton: FloatingActionButton(backgroundColor: const Color(0xFF1A237E), onPressed: _showCreateDialog, child: const Icon(Icons.add, color: Colors.white)),
  );
}

// --- 3. UPDATED EVALUATION FORM WITH LIMIT VALIDATION ---
class EvaluationForm extends StatefulWidget {
  final String topic;
  const EvaluationForm({super.key, required this.topic});
  @override State<EvaluationForm> createState() => _EvaluationFormState();
}

class _EvaluationFormState extends State<EvaluationForm> {
  final _formKey = GlobalKey<FormState>();
  final _remarks = TextEditingController();
  final _eRoll = TextEditingController();
  final Map<String, TextEditingController> _controllers = {};
  List<String> activeStudentList = [];
  String? selectedStudent;
  List<String> currentAttributes = [];
  final _studentSearchCtrl = TextEditingController();

  @override void initState() { super.initState(); _loadEvaluator(); _fetchStudents(); _setDynamicAttributes(); }

  Future<void> _loadEvaluator() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() { _eRoll.text = prefs.getString('evaluator_id') ?? ""; });
  }

  _fetchStudents() async {
    final prefs = await SharedPreferences.getInstance();
    String? cached = prefs.getString('offline_students');
    if (cached != null) {
      final data = json.decode(cached);
      List list = (data is List) ? data : (data['students'] ?? data['data'] ?? []);
      setState(() { 
        activeStudentList = list.map<String>((e) {
          String roll = (e['roll_no'] ?? e['rollno'] ?? "").toString();
          String name = (e['student_name'] ?? e['name'] ?? "").toString();
          return roll.isNotEmpty ? "$roll - $name" : name;
        }).where((s) => s.trim().isNotEmpty).toList(); 
      });
    }
  }

  void _setDynamicAttributes() async {
    final prefs = await SharedPreferences.getInstance();
    String? cached = prefs.getString('offline_topics');
    if (cached != null) {
      final decoded = json.decode(cached);
      List topicsList = (decoded is List) ? decoded : (decoded['topics'] ?? decoded['data'] ?? []);
      var currentTopicData = topicsList.firstWhere((t) => t['topic_name'].toString().trim() == widget.topic.trim(), orElse: () => null);

      if (currentTopicData != null && currentTopicData['attributes'] != null) {
        setState(() {
          var attrData = currentTopicData['attributes'];
          currentAttributes = (attrData is String) ? List<String>.from(json.decode(attrData)) : List<String>.from(attrData);
          _controllers.clear();
          for (var attr in currentAttributes) { _controllers[attr] = TextEditingController(); }
        });
        return;
      }
    }
    setState(() {
      currentAttributes = ['Presentation/10', 'Concepts/10', 'Wardrobe/5', 'Confidence/10'];
      _controllers.clear();
      for (var attr in currentAttributes) { _controllers[attr] = TextEditingController(); }
    });
  }

  void _checkAndPopulateData(String studentId) async {
    final prefs = await SharedPreferences.getInstance();
    List<String> logs = prefs.getStringList('offline_evaluations') ?? [];
    
    int existingIndex = logs.indexWhere((log) {
      var d = json.decode(log);
      return d['student_roll'] == studentId && d['topic_name'] == widget.topic;
    });

    if (existingIndex != -1) {
      var existingData = json.decode(logs[existingIndex]);
      setState(() {
        _remarks.text = existingData['comments'] ?? "";
        for (var attr in currentAttributes) {
          _controllers[attr]?.text = (existingData[attr] ?? "").toString();
        }
      });
    } else {
      _remarks.clear();
      for (var ctrl in _controllers.values) { ctrl.clear(); }
    }
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.topic), backgroundColor: const Color(0xFF1A237E), foregroundColor: Colors.white),
    body: Form(key: _formKey, child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(children: [
      TextFormField(controller: _eRoll, readOnly: true, decoration: const InputDecoration(labelText: "Evaluator ID", border: OutlineInputBorder(), filled: true, fillColor: Color(0xFFF5F5F5))),
      const SizedBox(height: 20),
      Autocomplete<String>(
        optionsBuilder: (v) => activeStudentList.where((s) => s.toLowerCase().contains(v.text.toLowerCase())),
        onSelected: (s) { 
          setState(() { selectedStudent = s; }); 
          _checkAndPopulateData(s);
        },
        fieldViewBuilder: (ctx, ctrl, node, onSubmit) {
          if (_studentSearchCtrl.text.isEmpty) _studentSearchCtrl.text = ctrl.text;
          return TextFormField(controller: ctrl, focusNode: node, decoration: const InputDecoration(labelText: "Search Student", border: OutlineInputBorder(), prefixIcon: Icon(Icons.search)));
        }
      ),

      // DYNAMIC VALIDATED ATTRIBUTES
      ...currentAttributes.map((attrFull) {
        List<String> parts = attrFull.split('/');
        String name = parts[0];
        double max = parts.length > 1 ? double.tryParse(parts[1]) ?? 10 : 10;

        return Padding(
          padding: const EdgeInsets.only(top: 15),
          child: TextFormField(
            controller: _controllers[attrFull],
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: "$name Marks", 
              helperText: "Limit: $max marks",
              border: const OutlineInputBorder()
            ),
            validator: (value) {
              if (value == null || value.isEmpty) return "Required";
              double? val = double.tryParse(value);
              if (val == null) return "Invalid";
              if (val > max) return "Max limit is $max";
              return null;
            },
          ),
        );
      }),

      const SizedBox(height: 15),
      TextFormField(controller: _remarks, decoration: const InputDecoration(labelText: "Remarks/Notes", border: OutlineInputBorder())),
      const SizedBox(height: 30),
      ElevatedButton(style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 55), backgroundColor: const Color(0xFF1A237E)), onPressed: () async {
        if (selectedStudent == null) return;
        if (!_formKey.currentState!.validate()) return; // Validation Trigger
        
        final record = {"evaluator_roll": _eRoll.text, "student_roll": selectedStudent, "topic_name": widget.topic, "comments": _remarks.text};
        _controllers.forEach((k, v) => record[k] = v.text);
        
        final prefs = await SharedPreferences.getInstance();
        List<String> logs = prefs.getStringList('offline_evaluations') ?? [];
        logs.removeWhere((log) {
           var d = json.decode(log);
           return d['student_roll'] == selectedStudent && d['topic_name'] == widget.topic;
        });
        
        logs.add(json.encode(record));
        await prefs.setStringList('offline_evaluations', logs);
        
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Evaluation Saved!")));
        
        setState(() {
          selectedStudent = null;
          _remarks.clear();
          for (var ctrl in _controllers.values) { ctrl.clear(); }
        });
      }, child: const Text("SAVE & NEXT STUDENT", style: TextStyle(color: Colors.white)))
    ]))),
  );
}

// --- 4. REPORT PAGE ---
class ReportPage extends StatefulWidget {
  final String topicName;
  const ReportPage({super.key, required this.topicName});
  @override State<ReportPage> createState() => _ReportPageState();
}
class _ReportPageState extends State<ReportPage> {
  List localData = [];
  @override void initState() { super.initState(); _load(); }
  _load() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> logs = prefs.getStringList('offline_evaluations') ?? [];
    setState(() => localData = logs.map((e) => json.decode(e)).where((el) => el['topic_name'] == widget.topicName).toList());
  }
  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF0F2F8),
    appBar: AppBar(title: Text(widget.topicName), backgroundColor: const Color(0xFF1A237E), foregroundColor: Colors.white),
    body: localData.isEmpty ? const Center(child: Text("No records found")) : ListView.builder(
      padding: const EdgeInsets.all(12), itemCount: localData.length,
      itemBuilder: (context, index) {
        var r = localData[index];
        List marks = r.entries.where((e) => !['student_roll', 'topic_name', 'comments', 'evaluator_roll'].contains(e.key)).toList();
        return Card(
          margin: const EdgeInsets.only(bottom: 12), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text("Student ID: ${r['student_roll']}", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF1A237E))),
              const Divider(),
              const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text("Assessment", style: TextStyle(fontWeight: FontWeight.bold)), Text("Obtained", style: TextStyle(fontWeight: FontWeight.bold))]),
              const SizedBox(height: 8),
              ...marks.map((m) => Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [Text(m.key.split('/').first), Text("${m.value}.0", style: const TextStyle(fontWeight: FontWeight.bold))]))).toList(),
              const Divider(),
              if (r['comments'].toString().isNotEmpty) Text("Notes: ${r['comments']}", style: const TextStyle(fontStyle: FontStyle.italic, color: Colors.black54)),
          ])),
        );
      },
    ),
  );
}

// --- 5. SYNC SCREEN ---
class SyncReviewScreen extends StatefulWidget {
  const SyncReviewScreen({super.key});
  @override State<SyncReviewScreen> createState() => _SyncReviewScreenState();
}
class _SyncReviewScreenState extends State<SyncReviewScreen> {
  List records = []; bool isUploading = false;
  @override void initState() { super.initState(); _load(); }
  _load() async {
    final prefs = await SharedPreferences.getInstance();
    List<String> logs = prefs.getStringList('offline_evaluations') ?? [];
    setState(() => records = logs.map((e) => json.decode(e)).toList());
  }

  Future<void> _syncNow() async {
    if (records.isEmpty) return;
    setState(() => isUploading = true);
    try {
      final res = await http.post(Uri.parse("https://buildshere.cc/api/submit_data.php"), body: {"data": json.encode(records)}).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('offline_evaluations');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Data Synced Successfully!")));
        Navigator.pop(context);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Sync Failed: $e")));
    } finally { setState(() => isUploading = false); }
  }

  @override Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xFFF4F7FA),
    appBar: AppBar(title: const Text("Sync Review"), backgroundColor: const Color(0xFF1A237E), foregroundColor: Colors.white),
    body: Column(children: [
      Container(
        padding: const EdgeInsets.all(20), 
        color: Colors.orange.withOpacity(0.1), 
        child: Row(children: [
          const Icon(Icons.info_outline, color: Colors.orange), 
          const SizedBox(width: 15), 
          Expanded(child: Text("${records.length} records waiting to be uploaded.", style: const TextStyle(fontWeight: FontWeight.w500)))
        ])
      ),
      Expanded(child: records.isEmpty ? const Center(child: Text("No data to sync")) : ListView.builder(padding: const EdgeInsets.all(15), itemCount: records.length, itemBuilder: (c, i) => Card(child: ListTile(leading: const Icon(Icons.pending_actions, color: Colors.blue), title: Text(records[i]['student_roll']), subtitle: Text(records[i]['topic_name']))))),
      Padding(padding: const EdgeInsets.all(20), child: ElevatedButton(style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 60), backgroundColor: const Color(0xFF1A237E)), onPressed: isUploading || records.isEmpty ? null : _syncNow, child: isUploading ? const CircularProgressIndicator(color: Colors.white) : const Text("SYNC TO SERVER NOW", style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold))))
    ]),
  );
}