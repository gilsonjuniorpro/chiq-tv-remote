import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/repositories/tv_remote_repository.dart';
import 'ui/core/theme/chiq_theme.dart';
import 'ui/features/remote/view_models/remote_view_model.dart';
import 'ui/features/remote/views/remote_home_view.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarBrightness: Brightness.dark,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: ChiqTheme.chassisBg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const ChiqTvRemoteApp());
}

class ChiqTvRemoteApp extends StatefulWidget {
  const ChiqTvRemoteApp({
    super.key,
    this.repository,
  });

  final TvRemoteRepository? repository;

  @override
  State<ChiqTvRemoteApp> createState() => _ChiqTvRemoteAppState();
}

class _ChiqTvRemoteAppState extends State<ChiqTvRemoteApp> {
  late final TvRemoteRepository _repository;
  late final RemoteViewModel _viewModel;
  late final bool _ownsRepository;

  @override
  void initState() {
    super.initState();
    _ownsRepository = widget.repository == null;
    _repository = widget.repository ?? TvRemoteRepository();
    _viewModel = RemoteViewModel(repository: _repository)..initialize();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    if (_ownsRepository) {
      _repository.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CHiQ L32G5NW Remote',
      debugShowCheckedModeBanner: false,
      theme: ChiqTheme.darkTheme(),
      home: RemoteHomeView(viewModel: _viewModel),
    );
  }
}
