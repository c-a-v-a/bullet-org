import 'package:bullet_org/controllers/year_selector_page_controller.dart';
import 'package:bullet_org/stores/entry_archive_store.dart';
import 'package:bullet_org/ui/screens/month_selector_page.dart';
import 'package:material_ui/material_ui.dart';

class YearSelectorPage extends StatefulWidget {
  const YearSelectorPage({
    super.key,
    required this.store,
  });

  final EntryArchiveStore store;

  @override
  State<YearSelectorPage> createState() => _YearSelectorPageState();
}

class _YearSelectorPageState extends State<YearSelectorPage> {
  late final YearSelectorPageController _controller;

  @override
  void initState() {
    super.initState();
    _controller = YearSelectorPageController(store: widget.store);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(title: const Text('Select Year')),
          body: _buildBody(),
        );
      },
    );
  }

  Widget _buildBody() {
    if (_controller.isLoading && _controller.years.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_controller.error != null && _controller.years.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_controller.error!),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _controller.retryLoad,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    final years = _controller.years;

    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: years.length,
      itemBuilder: (context, index) {
        final year = years[index];

        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: const Icon(Icons.calendar_month),
            title: Text(
              year,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MonthSelectorPage(
                    year: year,
                    store: widget.store,
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}