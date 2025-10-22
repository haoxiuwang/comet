import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shared_preferences/shared_preferences.dart';

final server = InAppLocalhostServer(documentRoot: 'assets/web');


void main() async { 
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: Colors.transparent, // 状态栏透明
    statusBarIconBrightness: Brightness.dark, // 状态栏图标颜色
  ));
 

  await server.start();
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MyApp());
}

// ✅ 顶层 MaterialApp
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: "Multi WebView Browser",
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark(),
      home: const SimpleBrowserApp(),
    );
  }
}

class SimpleBrowserApp extends StatefulWidget {
  const SimpleBrowserApp({super.key});

  @override
  State<SimpleBrowserApp> createState() => _SimpleBrowserAppState();
}

class _SimpleBrowserAppState extends State<SimpleBrowserApp> {
  final Map<int, InAppWebViewController?> _controllers = {};
  int _currentIndex = 0;
  String _selectedText = "";

  String _homeUrl = "http://localhost:8080";
  String _aiService = "ChatGPT";
  String _dictionary = "Bing.com";
  String _favorate = "http://localhost:8080";

  final Map<String, String> _aiUrls = {
    "ChatGPT": "https://chat.openai.com",
    "Claude": "https://claude.ai",
    "Gemini": "https://gemini.google.com",
    "DeepSeek": "https://deepseek.com"
  };

  final Map<String, String> _dictUrls = {
    "Bing.com": "https://www.bing.com/dict/search?q=",
    "Bing.cn": "https://www.bing.cn/dict/search?q=",
    "Cambridge": "https://dictionary.cambridge.org/dictionary/english/",
  };
  Future<void> saveHistory(url) async {
    final prefs = await SharedPreferences.getInstance();      
    await prefs.setString('webview_history_url', url);
  }

  Future<String> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();   
      final url = prefs.getString('webview_history_url') ?? "http://localhost:8080";
      
      return url;
  }
  // @override
  // void initState() {
  //   super.initState();

  //   // 启动异步任务
  //   _initHomeUrl();
  // }

  Future<void> _initHomeUrl() async {
    final url = await loadHistory();
    _homeUrl = url;
    setState(() {
      _homeUrl = url;
    });
    // _controllers[0]?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }
  
  Future<bool> _showExitDialog() async {
  final result = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) {
      return AlertDialog(
        backgroundColor: Colors.grey[900],
        title: const Text("确认退出",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: const Text("是否要退出应用？",
            style: TextStyle(color: Colors.white70)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text("取消", style: TextStyle(color: Colors.white70)),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text("退出", style: TextStyle(color: Colors.redAccent)),
          ),
        ],
      );
    },
  );

  return result ?? false; // 未选择时默认为不退出
}
  Future<void> _longPress(int index) async{
    final controller = _controllers[index];
    if (controller != null && await controller.canGoForward()) {
      controller.goForward();
      return;
    }
  }
  Widget build_b(BuildContext context){
    return SafeArea(
      child:build_a(context)
    );
  }
  Widget build_a(BuildContext context) {
 
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // ---------------- 主体 WebView ----------------
          IndexedStack(
            index: _currentIndex,
            children: List.generate(3, (index) {
              final urls = [
                _homeUrl,
                _aiUrls[_aiService]!,
                "${_dictUrls[_dictionary]}example"
              ];
              return InAppWebView(
                initialUrlRequest: URLRequest(url: WebUri(urls[index])),
                initialSettings: InAppWebViewSettings(
                //   transparentBackground: true,
                  mediaPlaybackRequiresUserGesture: false,
                  useHybridComposition: true,
                  supportZoom: true,          // ✅ 允许缩放
                ),
                onWebViewCreated: (controller) async{
                  
                  _controllers[index] = controller;
                  if (index == 0) {
                    
                    controller.addJavaScriptHandler(
                      handlerName: "textSelected",
                      callback: (args) {
                        final text = args.isNotEmpty ? args[0] : "";
                        if (text is String && text.isNotEmpty) {
                          setState(() => _selectedText = text);
                        }
                        return null;
                      },
                    );
                  }
                   _controllers[index] = controller;
                  if (index == 0) {
                    final url = await loadHistory();
                    await controller.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
                  }
                },
                onLoadStop: (controller, url) async {
                  if (index == 0) {
                    await controller.evaluateJavascript(source: """
                      document.addEventListener('selectionchange', function() {
                        var sel = window.getSelection().toString();
                        if (sel.length > 0) {
                          window.flutter_inappwebview.callHandler('textSelected', sel);
                        }
                      });
                    """);
                    
                    
                    await saveHistory(url.toString());
                    setState(() {                       
                        _homeUrl = url.toString();
                    });  
                    
                    
                  }                 
                  
                },
                onLoadError: (controller, url, code, message) {
                  print("❌ WebView load error: $message");
                },
                onConsoleMessage: (controller, consoleMessage) {
                  print("🪶 JS Console: ${consoleMessage.message}");
                },
                onLoadHttpError: (controller, url, statusCode, description) {
                  print("⚠️ HTTP error [$statusCode]: $description");
                },
              );
            }),
          ),

          // ---------------- 左侧纵向浮动按钮 ----------------
          Positioned(
            top: 100,
            left: 8,
            child: Column(
              children: [
                FloatingActionButton(
                  heroTag: "menu",
                  mini: true,
                  backgroundColor: Color.fromARGB(200, 66, 66, 66), // ✅ 半透明黑
                  child: const Icon(Icons.menu),
                  tooltip: "设置",
                  onPressed: () => _showSettingsDialog(context),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onLongPress: () {
                    _longPress(0);  
                    // print("long press");                
                  },
                  child: FloatingActionButton(
                    heroTag: "browser",
                    mini: true,
                    backgroundColor: const Color.fromARGB(200, 66, 66, 66),
                    // tooltip: "浏览器",
                    onPressed: () => setState(() {
                      _currentIndex = 0;
                    }),
                    child: const Icon(Icons.public),
                  ),
                ),
                const SizedBox(height: 12),
                GestureDetector(
                  onLongPress: () {
                    _longPress(1);  
                    // print("long press");                
                  },
                  child:FloatingActionButton(
                  heroTag: "chat",
                  mini: true,
                  backgroundColor: Color.fromARGB(200, 66, 66, 66), // ✅ 半透明黑
                  child: const Icon(Icons.chat_bubble),
                  // tooltip: "Chat",
                  onPressed: () => _openChatAndCopy(),
                )),
                const SizedBox(height: 12),
                GestureDetector(
                  onLongPress: () {
                    _longPress(2); 
                    // print("long press");                 
                  },
                  child:FloatingActionButton(
                  heroTag: "dict",
                  mini: true,
                  backgroundColor: Color.fromARGB(200, 66, 66, 66),
                  child: const Icon(Icons.book),
                  // tooltip: "词典",
                  onPressed: () => _openBingDictWithSelection(),
                )),
              ],
            ),
          ),
        ],
      ),
    );
  }
  @override
  @override
Widget build(BuildContext context) {
  return PopScope(
    canPop: false, // 阻止系统直接 pop
    onPopInvoked: (didPop) async {
      // 若 WebView 可以返回上一页，则优先回退网页
      final controller = _controllers[_currentIndex];
      if (controller != null && await controller.canGoBack()) {
        controller.goBack();
        return;
      }

      // 若当前不是主页，切回主页
      if (_currentIndex != 0) {
        setState(() => _currentIndex = 0);
        return;
      }

      // 弹出退出确认对话框
      final shouldExit = await _showExitDialog();
      if (shouldExit && context.mounted) {
        SystemNavigator.pop(); // 退出应用
      }
    },
    child: build_b(context),
  );
}

  // ---------------- 设置页 ----------------
  void _showSettingsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) {
        final TextEditingController searchCtrl = TextEditingController();
        searchCtrl.text = _homeUrl;
        return AlertDialog(
          backgroundColor: Colors.grey[900],
          title: const Text("⚙️ 应用设置",
              style: TextStyle(fontWeight: FontWeight.bold)),
          content: SizedBox(
            width: 400,
            child: ListView(
              shrinkWrap: true,
              children: [
                const Text("🔍 搜索或输入网址"),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: searchCtrl,
                        style: const TextStyle(color: Colors.white),
                        decoration: const InputDecoration(
                          hintText: "输入网址或搜索内容",
                          hintStyle: TextStyle(color: Colors.grey),
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        onSubmitted: (text) => _loadFromSearch(text),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.search, color: Colors.white),
                      onPressed: () => _loadFromSearch(searchCtrl.text),
                    )
                  ],
                ),
                const SizedBox(height: 20),
                const Text("🤖 人工智能服务"),
                DropdownButton<String>(
                  value: _aiService,
                  dropdownColor: Colors.grey[850],
                  items: _aiUrls.keys
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() {
                        _aiService = val;
                        _controllers[1]?.loadUrl(
                          urlRequest: URLRequest(url: WebUri(_aiUrls[val]!)),
                        );
                      });                      
                    }
                  },
                ),
                const SizedBox(height: 20),
                const Text("📚 在线词典"),
                DropdownButton<String>(
                  value: _dictionary,
                  dropdownColor: Colors.grey[850],
                  items: _dictUrls.keys
                      .map((e) => DropdownMenuItem(value: e, child: Text(e)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _dictionary = val);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("关闭", style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  // ---------------- 搜索/网址加载 ----------------
  void _loadFromSearch(String text) {
    if (text.trim().isEmpty) return;
    String url;
    if (text.startsWith("http")) {
      url = text;
    } else {
      url = "https://www.google.com/search?q=${Uri.encodeComponent(text)}";
    }
    setState(() {
      _homeUrl = url;
      _currentIndex = 0;
    });
    _controllers[0]?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }

  // ---------------- 打开 Chat 并复制选中文本 ----------------
  void _openChatAndCopy() async {
    if (_selectedText.isNotEmpty) {
      final msg = "请翻译：$_selectedText";
      await Clipboard.setData(ClipboardData(text: msg));
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("已复制到剪贴板，可粘贴到 Chat 页面")),
      );
    }
    setState(() => _currentIndex = 1);
  }

  // ---------------- 打开词典 ----------------
  void _openBingDictWithSelection() {
    String text = _selectedText.isNotEmpty ? _selectedText : "example";
    final dictUrl = "${_dictUrls[_dictionary]}${Uri.encodeComponent(text)}";
    _controllers[2]?.loadUrl(urlRequest: URLRequest(url: WebUri(dictUrl)));
    setState(() => _currentIndex = 2);
  }
  
}
