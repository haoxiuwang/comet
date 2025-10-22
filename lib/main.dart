import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));

  runApp(const MyApp());
}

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

  // 第一个 WebView 主页加载本地 React SPA
  String _homeAsset = "assets/web/index.html";

  String _aiService = "ChatGPT";
  String _dictionary = "Bing.com";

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

  // ---------------- 保存与加载历史 ----------------
  Future<void> saveHistory(String url) async {
    print(url);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('webview_history_url', url);
  }

  Future<String> loadHistory() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('webview_history_url') ?? "";
  }



  Future<void> _initHomeUrl() async {
    final url = await loadHistory();
    
    setState(() {
      _homeAsset = url;
    });
    // _controllers[0]?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }
   @override
  void initState() {
    super.initState();
    print("initState");
    // 启动异步任务
    _initHomeUrl();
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

    return result ?? false;
  }
  
  Future<void> _longPress(int index) async {
  final _index = index == -1 ? 0 : index;

  // 防止越界
  if (_index < 0 || _index >= _controllers.length) return;

  final InAppWebViewController? controller = _controllers[_index];
  if (controller == null) return; // 防止未初始化的情况

  // 当 index == -1 时切换到本地网页
  if (index == -1) {
    // await switchToLocal(controller);
    await controller.loadFile(assetFilePath: "assets/web/index.html");
    return;
  }

  // 其他情况：前进网页
  if (await controller.canGoForward()) {
    controller.goForward();
  }
}


  // ---------------- WebView 构建 ----------------
  Widget buildWebView() {
    return IndexedStack(
      index: _currentIndex,
      children: List.generate(3, (index) {
        final urls = [
          _homeAsset, // 第一个 WebView 加载本地 React SPA
          _aiUrls[_aiService]!,
          "${_dictUrls[_dictionary]}example"
        ];

        return InAppWebView(
          initialFile: index == 0 ? urls[0] : null,
          initialUrlRequest: index != 0
              ? URLRequest(url: WebUri(urls[index]))
              : null,
          initialSettings: InAppWebViewSettings(
            javaScriptEnabled: true,
            mediaPlaybackRequiresUserGesture: false,
            useHybridComposition: true,
            supportZoom: true,            
            allowFileAccess: true,
            // allowContentAccess: true,
          ),
          onWebViewCreated: (controller) async {
            _controllers[index] = controller;

            if (index == 0) {
              // 第一个 WebView 与 React SPA 通信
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
            } else {
              await controller.loadUrl(
                  urlRequest: URLRequest(url: WebUri(urls[index])));
            }
          },
          onLoadStop: (controller, url) async {
            if (index == 0 && url != null) {
              // 保存历史记录
              await saveHistory(url.toString());
              setState(() {
                _selectedText = _selectedText; // 可选刷新
              });

              // 添加文本选择监听
              await controller.evaluateJavascript(source: """
                document.addEventListener('selectionchange', function() {
                  var sel = window.getSelection().toString();
                  if (sel.length > 0) {
                    window.flutter_inappwebview.callHandler('textSelected', sel);
                  }
                });
              """);
            }
          },
          onConsoleMessage: (controller, consoleMessage) {
            print("🪶 JS Console: ${consoleMessage.message}");
          },
        );
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        final controller = _controllers[_currentIndex];
        if (controller != null && await controller.canGoBack()) {
          controller.goBack();
          return false;
        }

        if (_currentIndex != 0) {
          setState(() => _currentIndex = 0);
          return false;
        }

        final shouldExit = await _showExitDialog();
        if (shouldExit) SystemNavigator.pop();
        return false;
      },
      child: SafeArea(
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              buildWebView(),

              // 左侧纵向浮动按钮
              Positioned(
                top: 100,
                left: 8,
                child: Column(
                  children: [
                    GestureDetector(
                      onLongPress: () => _longPress(-1),
                      child:FloatingActionButton(
                      heroTag: "menu",
                      mini: true,
                      backgroundColor: const Color.fromARGB(200, 66, 66, 66),
                      child: const Icon(Icons.menu),                    
                      onPressed: () => _showSettingsDialog(context),
                    )),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onLongPress: () => _longPress(0),
                      child: FloatingActionButton(
                        heroTag: "browser",
                        mini: true,
                        backgroundColor: const Color.fromARGB(200, 66, 66, 66),
                        child: const Icon(Icons.public),
                        onPressed: () => setState(() => _currentIndex = 0),
                      ),
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onLongPress: () => _longPress(1),
                      child: FloatingActionButton(
                        heroTag: "chat",
                        mini: true,
                        backgroundColor: const Color.fromARGB(200, 66, 66, 66),
                        child: const Icon(Icons.chat_bubble),
                        onPressed: _openChatAndCopy,
                      ),
                    ),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onLongPress: () => _longPress(2),
                      child: FloatingActionButton(
                        heroTag: "dict",
                        mini: true,
                        backgroundColor: const Color.fromARGB(200, 66, 66, 66),
                        child: const Icon(Icons.book),
                        onPressed: _openBingDictWithSelection,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ---------------- 设置页 ----------------
  void _showSettingsDialog(BuildContext context) {
    final TextEditingController searchCtrl = TextEditingController();
    searchCtrl.text = "";
   
    showDialog(
      context: context,
      builder: (_) {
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
                            urlRequest: URLRequest(url: WebUri(_aiUrls[val]!)));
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
    
    String url = text.startsWith("http")
        ? text
        : "https://www.google.com/search?q=${Uri.encodeComponent(text)}";

    setState(() {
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
