import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'dart:io';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:flutter_foreground_task/models/foreground_task_event_action.dart';

String ai = "";
String dict = "";
void main() async {
 
  WidgetsFlutterBinding.ensureInitialized();
  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'music_channel',
      channelName: 'Music Background',
      channelDescription: 'Keep web audio playing',
    ),
    foregroundTaskOptions: ForegroundTaskOptions(
      //  interval: 5000,               // 更新间隔（毫秒）
      autoRunOnBoot: true,           // 开机自动启动
      allowWakeLock: true,           // 保持 CPU 唤醒
      eventAction: ForegroundTaskEventAction.repeat(5000), // 必填，自定义事件 Action
    ),
    iosNotificationOptions: const IOSNotificationOptions(
      showNotification: true,
      playSound: false,
    ),

  );

  final prefs = await SharedPreferences.getInstance();
  ai = prefs.getString("ai") ?? "DeepSeek";
  dict = prefs.getString("dict") ?? "Bing.cn";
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

  String _aiService = ai;//"DeepSeek";
  String _dictionary = dict;//"Bing.cn";

  final Map<String, String> _aiUrls = {
    "ChatGPT": "https://chat.openai.com",
    "Claude": "https://claude.ai",
    "Gemini": "https://gemini.google.com",
    "DeepSeek": "https://deepseek.com"
  };

  bool _fab_left = true;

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

Future<void> readData() async {
  final prefs = await SharedPreferences.getInstance();

  // final username = prefs.getString('username') ?? '未知用户';
  // final age = prefs.getInt('age') ?? 0;
  // final isLogin = prefs.getBool('isLogin') ?? false;
  // final tags = prefs.getStringList('tags') ?? [];

  // print('用户名: $username, 年龄: $age, 已登录: $isLogin, 标签: $tags');
}

Future<void> saveData() async {
  final prefs = await SharedPreferences.getInstance();
  
  // await prefs.setString('username', 'peter');
  // await prefs.setInt('age', 25);
  // await prefs.setBool('isLogin', true);
  // await prefs.setDouble('score', 98.6);
  // await prefs.setStringList('tags', ['flutter', 'dart']);
}

  Future<void> _initHomeUrl() async {
    final url = await loadHistory();
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _aiService = prefs.getString("ai")??"DeepSeek";
      _dictionary = prefs.getString("dict")??"Bing.cn";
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
            allowsInlineMediaPlayback: true,
            javaScriptEnabled: true,
            mediaPlaybackRequiresUserGesture: false,
            useHybridComposition: true,
            supportZoom: true,            
            allowFileAccess: true,
            allowBackgroundAudioPlaying: true, 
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
                    setState(() => _selectedText = text.replaceAll("\r\n"," ").replaceAll("\n"," "));
                  }
                  return null;
                },
              );
              // 音乐播放 / 暂停监听
              controller.addJavaScriptHandler(
                handlerName: "onPlayAudio",
                callback: (args) async {
                  await FlutterForegroundTask.startService(
                    notificationTitle: '播放中',
                    notificationText: '音乐后台播放中...',
                  );
                  // setState(() => _selectedText = "flutter is successful!");
                  return null;
                },
              );

              controller.addJavaScriptHandler(
                handlerName: "onPauseAudio",
                callback: (args) async {
                  await FlutterForegroundTask.stopService();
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
                left: _fab_left?8:null,
                right: _fab_left?null:8,
                child: Column(
                  children: [
                    GestureDetector(
                      onDoubleTap: () {
                        setState(()=>_fab_left = !_fab_left);
                      },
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
void _showOfflineBanner() {
  ScaffoldMessenger.of(context).showMaterialBanner(
    MaterialBanner(
      backgroundColor: Colors.grey.shade900, // 深灰背景
      content: const Text(
        '⚠️ 当前无网络连接',
        style: TextStyle(color: Colors.white), // 白色文字
      ),
      leading: const Icon(Icons.wifi_off, color: Colors.white70), // 淡白色图标
      actions: [
        TextButton(
          onPressed: () =>
              ScaffoldMessenger.of(context).hideCurrentMaterialBanner(),
          child: const Text(
            '关闭',
            style: TextStyle(color: Colors.white70), // 按钮白灰色文字
          ),
        ),
      ],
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
                      setState(()async{
                        _aiService = val;
                        final prefs = await SharedPreferences.getInstance();
                        prefs.setString("ai",val);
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
                      setState(() async{
                        _dictionary = val;
                        final prefs = await SharedPreferences.getInstance();
                        prefs.setString("dict",val);  
                      });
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
  void _loadFromSearch(String text) async{
    if(text.startsWith("assets/web")){
      print(text);
      try {
      await _controllers[0]?.loadFile(assetFilePath: text);
      // 可能会抛出异常的代码
      } catch (e) {
        _showOfflineBanner();
        return;
      }

      return;
    }
    String url = text.startsWith("http")
        ? text
        : "https://www.google.com/search?q=${Uri.encodeComponent(text)}";

    setState(() {
      _currentIndex = 0;
    });
    _controllers[0]?.loadUrl(urlRequest: URLRequest(url: WebUri(url)));
  }

  Future<bool> _checkInternetAccess() async {
    try {
      final result = await InternetAddress.lookup('google.com');
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } on SocketException {
      return false;
    }
  }
  // ---------------- 打开 Chat 并复制选中文本 ----------------
  void _openChatAndCopy() async {
    if(!await _checkInternetAccess()){
      _showOfflineBanner();
      return;
    }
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
  void _openBingDictWithSelection() async{
    if(!await _checkInternetAccess()){
      _showOfflineBanner();
      return;
    }
   
    String text = _selectedText.isNotEmpty ? _selectedText : "example";
    final dictUrl = "${_dictUrls[_dictionary]}${Uri.encodeComponent(text)}";
    _controllers[2]?.loadUrl(urlRequest: URLRequest(url: WebUri(dictUrl)));
    setState(() => _currentIndex = 2);
  }
}
