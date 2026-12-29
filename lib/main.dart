import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'src/media_source.dart';

void main() => runApp(const GlobalCinemaApp());

const bg = Color(0xFF090D18);
const panel = Color(0xFF151C2D);
const accent = Color(0xFFFFC857);

class GlobalCinemaApp extends StatelessWidget {
  const GlobalCinemaApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '全球影视 HD',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: accent, brightness: Brightness.dark),
      useMaterial3: true,
    ),
    home: const HomePage(),
  );
}

class Movie {
  Movie.fromJson(Map<String, dynamic> j)
      : id = j['id'] as int? ?? 0,
        title = (j['title'] ?? j['name'] ?? '未命名影片').toString(),
        overview = (j['overview'] ?? '').toString(),
        posterPath = j['poster_path'] as String?,
        backdropPath = j['backdrop_path'] as String?,
        releaseDate = (j['release_date'] ?? '').toString(),
        rating = (j['vote_average'] as num?)?.toDouble() ?? 0;
  final int id;
  final String title, overview, releaseDate;
  final String? posterPath, backdropPath;
  final double rating;
  String get posterUrl => posterPath == null ? '' : 'https://image.tmdb.org/t/p/w500' + posterPath!;
  String get backdropUrl => backdropPath == null ? '' : 'https://image.tmdb.org/t/p/w780' + backdropPath!;
  Map<String, dynamic> toJson() => {
    'id': id, 'title': title, 'overview': overview, 'poster_path': posterPath,
    'backdrop_path': backdropPath, 'release_date': releaseDate, 'vote_average': rating,
  };
}

class TmdbService {
  TmdbService(this.token);
  final String token;
  Future<List<Movie>> fetch({String category = 'now_playing', String? query}) async {
    final path = query == null ? '/3/movie/' + category : '/3/search/movie';
    final uri = Uri.https('api.themoviedb.org', path, {
      'language': 'zh-CN', 'page': '1', if (query != null) 'query': query,
    });
    final res = await http.get(uri, headers: {
      'Authorization': 'Bearer ' + token, 'accept': 'application/json',
    }).timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw Exception('影视资料服务返回 ' + res.statusCode.toString() + '，请检查 API Token');
    }
    final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    return (json['results'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>().map(Movie.fromJson).toList();
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int tab = 0;
  String token = '', category = 'now_playing';
  List<Movie> movies = [];
  List<Movie> favorites = [];
  bool loading = false;
  String? error;
  final search = TextEditingController();

  @override
  void initState() { super.initState(); _loadToken(); }

  Future<void> _loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString('tmdb_token') ?? '';
    final saved = prefs.getStringList('favorite_movies') ?? <String>[];
    favorites = saved.map((v) { try { return Movie.fromJson(jsonDecode(v) as Map<String, dynamic>); } catch (_) { return null; } })
        .whereType<Movie>().toList();
    if (mounted) { setState(() {}); if (token.isNotEmpty) _loadMovies(); }
  }

  Future<void> _saveToken(String value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tmdb_token', value.trim());
    if (!mounted) return;
    setState(() { token = value.trim(); error = null; });
    if (token.isNotEmpty) _loadMovies();
  }

  Future<void> _toggleFavorite(Movie movie) async {
    final index = favorites.indexWhere((m) => m.id == movie.id);
    setState(() { if (index >= 0) { favorites.removeAt(index); } else { favorites.insert(0, movie); } });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('favorite_movies', favorites.map((m) => jsonEncode(m.toJson())).toList());
  }

  Future<void> _loadMovies({String? query}) async {
    if (token.isEmpty) return;
    setState(() { loading = true; error = null; });
    try {
      final result = await TmdbService(token).fetch(category: category, query: query);
      if (mounted) setState(() => movies = result);
    } catch (e) {
      if (mounted) setState(() => error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _settings() async {
    final controller = TextEditingController(text: token);
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel,
      title: const Text('影视数据设置'),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('填写免费的 TMDB API Read Access Token，以加载实时电影资料。'),
        const SizedBox(height: 12),
        TextField(controller: controller, obscureText: true,
          decoration: const InputDecoration(hintText: '粘贴 API Read Access Token', border: OutlineInputBorder())),
        TextButton(
          onPressed: () => launchUrl(Uri.parse('https://www.themoviedb.org/settings/api'), mode: LaunchMode.externalApplication),
          child: const Text('前往 TMDB 获取 Token')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        FilledButton(onPressed: () { _saveToken(controller.text); Navigator.pop(ctx); }, child: const Text('保存')),
      ],
    ));
    controller.dispose();
  }

  void _category(String value) { setState(() => category = value); _loadMovies(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Row(children: [
      Icon(Icons.movie_filter_rounded, color: accent), SizedBox(width: 9),
      Text('全球影视 HD', style: TextStyle(fontWeight: FontWeight.w800)),
    ]), actions: [IconButton(onPressed: _settings, icon: const Icon(Icons.tune_rounded))]),
    body: IndexedStack(index: tab, children: [_discover(), _searchPage(), _favoritesPage(), _settingsPage()]),
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab, onDestinationSelected: (v) => setState(() => tab = v),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: '发现'),
        NavigationDestination(icon: Icon(Icons.search), label: '搜索'),
        NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: '收藏'),
        NavigationDestination(icon: Icon(Icons.settings_outlined), label: '设置'),
      ]),
  );

  Widget _discover() => RefreshIndicator(onRefresh: _loadMovies, child: ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    children: [
      Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(colors: [Color(0xFF28395C), Color(0xFF171D31)])),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('好电影，尽在掌握', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
          SizedBox(height: 7), Text('探索正在上映、热门与即将到来的影视作品'),
        ])),
      const SizedBox(height: 18),
      Wrap(spacing: 8, children: [
        _chip('正在上映', 'now_playing'), _chip('热门电影', 'popular'),
        _chip('即将上映', 'upcoming'), _chip('高分电影', 'top_rated'),
      ]),
      const SizedBox(height: 18),
      if (token.isEmpty) _tokenPrompt() else _movieContent(),
    ],
  ));

  Widget _chip(String label, String value) => ChoiceChip(
    label: Text(label), selected: category == value, onSelected: (_) => _category(value));

  Widget _tokenPrompt() => Container(padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18)),
    child: Column(children: [
      const Icon(Icons.key_rounded, size: 42, color: accent), const SizedBox(height: 10),
      const Text('连接影视资料库', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('首次使用需要配置免费的 TMDB API Read Access Token，之后即可加载最新电影资料。', textAlign: TextAlign.center),
      const SizedBox(height: 14),
      FilledButton.icon(onPressed: _settings, icon: const Icon(Icons.settings), label: const Text('现在配置')),
    ]));

  Widget _movieContent() {
    if (loading && movies.isEmpty) return const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()));
    if (error != null) return _message(error!, () => _loadMovies());
    if (movies.isEmpty) return _message('暂时没有影片数据，下拉刷新试试。', () => _loadMovies());
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Expanded(child: Text('影片列表', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold))),
        if (loading) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))]),
      const SizedBox(height: 12), ...movies.map(_movieTile),
    ]);
  }

  Widget _movieTile(Movie m) => Card(color: panel, margin: const EdgeInsets.only(bottom: 12), clipBehavior: Clip.antiAlias,
    child: InkWell(onTap: () => _showMovie(m), child: SizedBox(height: 142, child: Row(children: [
      SizedBox(width: 96, height: 142, child: m.posterUrl.isEmpty
        ? const Icon(Icons.movie_outlined, size: 42)
        : Image.network(m.posterUrl, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.broken_image_outlined))),
      Expanded(child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(m.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        const SizedBox(height: 6),
        Text(m.releaseDate.isEmpty ? '上映日期待定' : m.releaseDate, style: const TextStyle(color: Colors.white60, fontSize: 12)),
        const SizedBox(height: 6),
        Row(children: [const Icon(Icons.star_rounded, color: accent, size: 17), const SizedBox(width: 3), Text(m.rating.toStringAsFixed(1))]),
        const Spacer(),
        Text(m.overview.isEmpty ? '暂无剧情简介' : m.overview, maxLines: 2, overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ]))),
      IconButton(
        tooltip: favorites.any((f) => f.id == m.id) ? '取消收藏' : '加入收藏',
        onPressed: () => _toggleFavorite(m),
        icon: Icon(favorites.any((f) => f.id == m.id) ? Icons.favorite : Icons.favorite_border,
          color: favorites.any((f) => f.id == m.id) ? Colors.pinkAccent : Colors.white70),
      ),
    ]))));

  Widget _searchPage() => Padding(padding: const EdgeInsets.all(16), child: Column(children: [
    TextField(controller: search, textInputAction: TextInputAction.search,
      onSubmitted: (v) => _loadMovies(query: v.trim()),
      decoration: InputDecoration(hintText: '搜索电影名称', prefixIcon: const Icon(Icons.search),
        suffixIcon: IconButton(icon: const Icon(Icons.arrow_forward), onPressed: () => _loadMovies(query: search.text.trim())),
        filled: true, fillColor: panel, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
    const SizedBox(height: 14),
    Expanded(child: token.isEmpty ? Center(child: _tokenPrompt())
      : error != null ? _message(error!, () => _loadMovies(query: search.text.trim()))
      : loading ? const Center(child: CircularProgressIndicator())
      : ListView(children: movies.map(_movieTile).toList())),
  ]));

  Widget _favoritesPage() => favorites.isEmpty
      ? Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.favorite_border, size: 48, color: accent), const SizedBox(height: 12),
          const Text('还没有收藏影片', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6), const Text('在影片卡片右侧点击爱心，即可保存到这里。', textAlign: TextAlign.center),
        ])))
      : ListView(padding: const EdgeInsets.all(16), children: [
          Text('已收藏 ${favorites.length} 部影片', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12), ...favorites.map(_movieTile),
        ]);

  Widget _settingsPage() => ListView(padding: const EdgeInsets.all(16), children: [
    ListTile(tileColor: panel, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      leading: const Icon(Icons.vpn_key_outlined, color: accent), title: const Text('TMDB API Token'),
      subtitle: Text(token.isEmpty ? '尚未配置' : '已保存到本机'),
      trailing: const Icon(Icons.chevron_right), onTap: _settings),
    const SizedBox(height: 12),
    const Card(color: panel, child: Padding(padding: EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('版本 1.0.0'), SizedBox(height: 6),
      Text('影视资料由 TMDB 提供。实际观看渠道请以当地版权平台信息为准。'),
    ]))),
  ]);

  Widget _message(String text, VoidCallback retry) => Padding(padding: const EdgeInsets.all(28),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Icon(Icons.info_outline, size: 34, color: accent), const SizedBox(height: 10),
      Text(text, textAlign: TextAlign.center), const SizedBox(height: 12),
      OutlinedButton(onPressed: retry, child: const Text('重试')),
    ]));

  Future<void> _openDirectSource(Movie movie) async {
    final controller = TextEditingController();
    final url = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel,
      title: Text('播放：${movie.title}'),
      content: TextField(
        controller: controller,
        keyboardType: TextInputType.url,
        autofocus: true,
        decoration: const InputDecoration(
          hintText: '粘贴 MP4 或 m3u8 视频地址',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
        FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('播放')),
      ],
    ));
    controller.dispose();
    if (!mounted || url == null || url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri == null || !uri.hasScheme || !(uri.scheme == 'https' || uri.scheme == 'http')) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('请输入有效的 http 或 https 视频地址')));
      return;
    }
    await Navigator.push(context, MaterialPageRoute(
      builder: (_) => MoviePlayerPage(title: movie.title, videoUri: uri),
    ));
  }

  Future<void> _searchOpenSources(Movie movie) async {
    final provider = InternetArchiveProvider();
    final sources = await MediaSourceAggregator([provider]).search(movie.title);
    provider.close();
    final checker = MediaSourceHealthChecker();
    final health = await Future.wait(sources.map((source) => checker.check(source.uri)));
    checker.close();
    final checkedSources = <MapEntry<MediaSourceCandidate, SourceHealth>>[];
    for (var i = 0; i < sources.length; i++) {
      checkedSources.add(MapEntry(sources[i], health[i]));
    }
    checkedSources.sort((a, b) {
      if (a.value.available == b.value.available) {
        return a.value.latency.compareTo(b.value.latency);
      }
      return a.value.available ? -1 : 1;
    });
    if (!mounted) return;
    if (checkedSources.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('暂未找到带有明确开放许可且可直接播放的片源。')),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: panel,
      builder: (ctx) => SafeArea(
        child: SizedBox(
          height: MediaQuery.of(ctx).size.height * 0.62,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('开放授权片源：${movie.title}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 5),
                    Text('找到 ${checkedSources.length} 条候选线路；已优先排列可访问线路，清晰度以来源实际文件为准。',
                      style: const TextStyle(color: Colors.white60, fontSize: 12)),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.separated(
                  itemCount: checkedSources.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (ctx, index) {
                    final source = checkedSources[index].key;
                    final sourceHealth = checkedSources[index].value;
                    return ListTile(
                      leading: const Icon(Icons.play_circle_outline, color: accent),
                      title: Text(source.title, maxLines: 2, overflow: TextOverflow.ellipsis),
                      subtitle: Text('${source.provider} · ${source.format} · ${sourceHealth.available ? '可访问 · ${sourceHealth.latency.inMilliseconds} ms' : '暂不可访问'} · 清晰度未知'),
                      trailing: Icon(sourceHealth.available ? Icons.check_circle_outline : Icons.warning_amber_outlined,
                        color: sourceHealth.available ? Colors.greenAccent : Colors.orangeAccent),
                      onTap: () {
                        Navigator.pop(ctx);
                        Navigator.push(context, MaterialPageRoute(
                          builder: (_) => MoviePlayerPage(
                            title: source.title,
                            videoUri: source.uri,
                            fallbackUris: checkedSources
                                .where((entry) => entry.value.available &&
                                    entry.key.uri != source.uri)
                                .map((entry) => entry.key.uri)
                                .toList(),
                          ),
                        ));
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMovie(Movie m) {
    showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: panel,
      builder: (ctx) => SafeArea(child: Padding(padding: const EdgeInsets.all(18),
        child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (m.backdropUrl.isNotEmpty) ClipRRect(borderRadius: BorderRadius.circular(14),
            child: Image.network(m.backdropUrl, width: double.infinity, height: 180, fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink())),
          const SizedBox(height: 14),
          Text(m.title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('上映日期：' + (m.releaseDate.isEmpty ? '待定' : m.releaseDate) + '    评分：' + m.rating.toStringAsFixed(1)),
          const SizedBox(height: 14), Text(m.overview.isEmpty ? '暂无剧情简介。' : m.overview),
          const SizedBox(height: 18),
          SizedBox(width: double.infinity, child: FilledButton.icon(
            onPressed: () => _openDirectSource(m),
            icon: const Icon(Icons.play_circle_fill), label: const Text('输入片源地址并直接播放'))),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () => _searchOpenSources(m),
            icon: const Icon(Icons.video_library_outlined),
            label: const Text('搜索开放授权的可播放片源'))),
          const SizedBox(height: 8),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () => launchUrl(Uri.https('www.justwatch.com', '/us/search', {'q': m.title}), mode: LaunchMode.externalApplication),
            icon: const Icon(Icons.travel_explore), label: const Text('查询正版观看渠道'))),
          const SizedBox(height: 8),
          const Text('播放器支持可直接访问的 MP4、HLS（m3u8）等视频地址。自动片源发现与多来源解析仍在开发中。',
            style: TextStyle(color: Colors.white60, fontSize: 12)),
        ])))));
  }
}


class MoviePlayerPage extends StatefulWidget {
  const MoviePlayerPage({
    super.key,
    required this.title,
    required this.videoUri,
    this.fallbackUris = const [],
  });
  final String title;
  final Uri videoUri;
  final List<Uri> fallbackUris;

  @override
  State<MoviePlayerPage> createState() => _MoviePlayerPageState();
}

class _MoviePlayerPageState extends State<MoviePlayerPage> {
  VideoPlayerController? _controller;
  bool _loading = true;
  bool _switching = false;
  int _sourceIndex = 0;
  String? _error;

  List<Uri> get _allSources => [widget.videoUri, ...widget.fallbackUris];

  @override
  void initState() {
    super.initState();
    _initializeSource(0);
  }

  Future<void> _initializeSource(int index) async {
    final sources = _allSources;
    if (index >= sources.length) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '所有候选线路均无法初始化播放，请稍后重试或选择其他片源。';
        });
      }
      return;
    }

    final controller = VideoPlayerController.networkUrl(sources[index]);
    try {
      await controller.initialize().timeout(const Duration(seconds: 20));
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _sourceIndex = index;
        _loading = false;
        _error = null;
      });
      controller.addListener(_handleControllerUpdate);
      await controller.play();
    } catch (error) {
      await controller.dispose();
      if (!mounted) return;
      _controller = null;
      await _initializeSource(index + 1);
    }
  }

  void _handleControllerUpdate() {
    final controller = _controller;
    if (controller != null &&
        controller.value.errorDescription != null &&
        !_switching) {
      _switchToNext(_sourceIndex + 1);
    }
    if (mounted) setState(() {});
  }

  Future<void> _switchToNext(int nextIndex) async {
    if (_switching) return;
    _switching = true;
    final previous = _controller;
    _controller = null;
    await previous?.dispose();
    if (!mounted) {
      _switching = false;
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    await _initializeSource(nextIndex);
    _switching = false;
  }

  @override
  void dispose() {
    _controller?.removeListener(_handleControllerUpdate);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: Center(
        child: _loading
            ? const CircularProgressIndicator()
            : _error != null
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  )
                : controller == null
                    ? const Text('播放器尚未准备好')
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          AspectRatio(
                            aspectRatio: controller.value.aspectRatio > 0
                                ? controller.value.aspectRatio
                                : 16 / 9,
                            child: VideoPlayer(controller),
                          ),
                          const SizedBox(height: 8),
                          Text('当前线路：${_sourceIndex + 1}/${_allSources.length}',
                              style: const TextStyle(color: Colors.white60, fontSize: 12)),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                iconSize: 42,
                                icon: Icon(controller.value.isPlaying
                                    ? Icons.pause_circle
                                    : Icons.play_circle),
                                onPressed: () {
                                  setState(() {
                                    controller.value.isPlaying
                                        ? controller.pause()
                                        : controller.play();
                                  });
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.replay_10),
                                onPressed: () {
                                  final target = controller.value.position -
                                      const Duration(seconds: 10);
                                  controller.seekTo(target < Duration.zero
                                      ? Duration.zero
                                      : target);
                                },
                              ),
                              IconButton(
                                icon: const Icon(Icons.forward_10),
                                onPressed: () => controller.seekTo(
                                  controller.value.position +
                                      const Duration(seconds: 10),
                                ),
                              ),
                            ],
                          ),
                          VideoProgressIndicator(controller, allowScrubbing: true),
                        ],
                      ),
      ),
    );
  }
}
