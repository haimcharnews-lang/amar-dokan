import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = Store();
  await store.load();
  runApp(AmarDokanApp(store: store));
}

class Product {
  String name;
  double buyPrice;
  double sellPrice;
  int stock;

  Product({
    required this.name,
    required this.buyPrice,
    required this.sellPrice,
    required this.stock,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'buyPrice': buyPrice,
        'sellPrice': sellPrice,
        'stock': stock,
      };

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        name: j['name'] ?? '',
        buyPrice: (j['buyPrice'] ?? 0).toDouble(),
        sellPrice: (j['sellPrice'] ?? 0).toDouble(),
        stock: (j['stock'] ?? 0).toInt(),
      );
}

class Sale {
  String productName;
  int quantity;
  double amount;
  double profit;
  String date;

  Sale({
    required this.productName,
    required this.quantity,
    required this.amount,
    required this.profit,
    required this.date,
  });

  Map<String, dynamic> toJson() => {
        'productName': productName,
        'quantity': quantity,
        'amount': amount,
        'profit': profit,
        'date': date,
      };

  factory Sale.fromJson(Map<String, dynamic> j) => Sale(
        productName: j['productName'] ?? '',
        quantity: (j['quantity'] ?? 0).toInt(),
        amount: (j['amount'] ?? 0).toDouble(),
        profit: (j['profit'] ?? 0).toDouble(),
        date: j['date'] ?? '',
      );
}

class Customer {
  String name;
  double due;

  Customer({required this.name, required this.due});

  Map<String, dynamic> toJson() => {'name': name, 'due': due};

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
        name: j['name'] ?? '',
        due: (j['due'] ?? 0).toDouble(),
      );
}

class Store extends ChangeNotifier {
  List<Product> products = [];
  List<Sale> sales = [];
  List<Customer> customers = [];

  static const _productsKey = 'products';
  static const _salesKey = 'sales';
  static const _customersKey = 'customers';

  double get totalSales => sales.fold(0, (s, x) => s + x.amount);
  double get totalProfit => sales.fold(0, (s, x) => s + x.profit);
  double get totalDue => customers.fold(0, (s, x) => s + x.due);

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    try {
      final a = p.getString(_productsKey);
      final b = p.getString(_salesKey);
      final c = p.getString(_customersKey);

      if (a != null) {
        products = (jsonDecode(a) as List)
            .map((e) => Product.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      if (b != null) {
        sales = (jsonDecode(b) as List)
            .map((e) => Sale.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      if (c != null) {
        customers = (jsonDecode(c) as List)
            .map((e) => Customer.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    } catch (_) {
      products = [];
      sales = [];
      customers = [];
    }
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_productsKey, jsonEncode(products.map((e) => e.toJson()).toList()));
    await p.setString(_salesKey, jsonEncode(sales.map((e) => e.toJson()).toList()));
    await p.setString(_customersKey, jsonEncode(customers.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  Map<String, dynamic> backupMap() => {
        'app': 'আমার দোকান',
        'version': 1,
        'backupDate': DateTime.now().toIso8601String(),
        'products': products.map((e) => e.toJson()).toList(),
        'sales': sales.map((e) => e.toJson()).toList(),
        'customers': customers.map((e) => e.toJson()).toList(),
      };

  Future<String> backupToFile() async {
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/amar_dokan_backup_${DateTime.now().millisecondsSinceEpoch}.json',
    );
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(backupMap()),
      flush: true,
    );
    return file.path;
  }

  Future<void> restoreFromFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
      withData: true,
    );
    if (result == null) return;

    String text;
    final picked = result.files.single;
    if (picked.bytes != null) {
      text = utf8.decode(picked.bytes!);
    } else if (picked.path != null) {
      text = await File(picked.path!).readAsString();
    } else {
      throw Exception('ফাইল পড়া যায়নি');
    }

    final data = jsonDecode(text);
    if (data is! Map) throw Exception('ভুল ব্যাকআপ ফাইল');

    final newProducts = (data['products'] as List? ?? [])
        .map((e) => Product.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final newSales = (data['sales'] as List? ?? [])
        .map((e) => Sale.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final newCustomers = (data['customers'] as List? ?? [])
        .map((e) => Customer.fromJson(Map<String, dynamic>.from(e)))
        .toList();

    products = newProducts;
    sales = newSales;
    customers = newCustomers;
    await save();
  }

  Future<void> clearAll() async {
    products = [];
    sales = [];
    customers = [];
    await save();
  }
}

class AmarDokanApp extends StatelessWidget {
  final Store store;
  const AmarDokanApp({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'আমার দোকান',
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        scaffoldBackgroundColor: const Color(0xffF5F7FA),
      ),
      home: HomePage(store: store),
    );
  }
}

class HomePage extends StatefulWidget {
  final Store store;
  const HomePage({super.key, required this.store});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardPage(store: widget.store, onOpen: (i) => setState(() => index = i)),
      ProductPage(store: widget.store),
      SalesPage(store: widget.store),
      DuePage(store: widget.store),
      ReportPage(store: widget.store),
    ];

    return Scaffold(
      body: SafeArea(child: pages[index]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'হোম'),
          NavigationDestination(icon: Icon(Icons.inventory_2), label: 'পণ্য'),
          NavigationDestination(icon: Icon(Icons.shopping_cart), label: 'বিক্রি'),
          NavigationDestination(icon: Icon(Icons.people), label: 'বাকি'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'রিপোর্ট'),
        ],
      ),
    );
  }
}

class DashboardPage extends StatelessWidget {
  final Store store;
  final ValueChanged<int> onOpen;
  const DashboardPage({super.key, required this.store, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: store,
      builder: (_, __) => CustomScrollView(
        slivers: [
          const SliverAppBar(
            pinned: true,
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
            title: Text('আমার দোকান', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 30),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const Text('আসসালামু আলাইকুম 👋',
                    style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
                const SizedBox(height: 5),
                const Text('দোকানের হিসাব দেখুন', style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 18),
                Row(children: [
                  Expanded(child: _card('মোট বিক্রি', '৳ ${store.totalSales.toStringAsFixed(0)}',
                      Icons.shopping_cart, Colors.blue)),
                  const SizedBox(width: 12),
                  Expanded(child: _card('মোট লাভ', '৳ ${store.totalProfit.toStringAsFixed(0)}',
                      Icons.trending_up, Colors.green)),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: _card('মোট পণ্য', '${store.products.length}',
                      Icons.inventory_2, Colors.orange)),
                  const SizedBox(width: 12),
                  Expanded(child: _card('মোট বাকি', '৳ ${store.totalDue.toStringAsFixed(0)}',
                      Icons.account_balance_wallet, Colors.red)),
                ]),
                const SizedBox(height: 25),
                const Text('দ্রুত কাজ',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: _action('পণ্য', Icons.inventory_2, Colors.blue, () => onOpen(1))),
                  const SizedBox(width: 12),
                  Expanded(child: _action('বিক্রি', Icons.shopping_cart, Colors.green, () => onOpen(2))),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(child: _action('বাকি', Icons.people, Colors.orange, () => onOpen(3))),
                  const SizedBox(width: 12),
                  Expanded(child: _action('রিপোর্ট', Icons.bar_chart, Colors.purple, () => onOpen(4))),
                ]),
                const SizedBox(height: 25),
                const Text('সাম্প্রতিক বিক্রি',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                if (store.sales.isEmpty)
                  const Center(child: Padding(
                    padding: EdgeInsets.all(25),
                    child: Text('এখনও কোনো বিক্রি হয়নি'),
                  )),
                ...store.sales.reversed.take(10).map((s) => Card(
                      child: ListTile(
                        leading: const CircleAvatar(child: Icon(Icons.shopping_bag)),
                        title: Text(s.productName),
                        subtitle: Text('পরিমাণ: ${s.quantity}'),
                        trailing: Text('৳ ${s.amount.toStringAsFixed(0)}',
                            style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                      ),
                    )),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => BackupPage(store: store)),
                  ),
                  icon: const Icon(Icons.backup),
                  label: const Text('ব্যাকআপ / ডাটা ফিরিয়ে আনুন'),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _card(String title, String value, IconData icon, Color color) => Card(
        elevation: 0,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: color, size: 30),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 4),
            Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          ]),
        ),
      );

  static Widget _action(String title, IconData icon, Color color, VoidCallback tap) => Card(
        elevation: 0,
        child: InkWell(
          onTap: tap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(children: [
              Icon(icon, size: 32, color: color),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
            ]),
          ),
        ),
      );
}

class ProductPage extends StatefulWidget {
  final Store store;
  const ProductPage({super.key, required this.store});

  @override
  State<ProductPage> createState() => _ProductPageState();
}

class _ProductPageState extends State<ProductPage> {
  final name = TextEditingController();
  final buy = TextEditingController();
  final sell = TextEditingController();
  final stock = TextEditingController();

  void add() async {
    final n = name.text.trim();
    final b = double.tryParse(buy.text.trim());
    final s = double.tryParse(sell.text.trim());
    final st = int.tryParse(stock.text.trim());

    if (n.isEmpty || b == null || s == null || st == null || b < 0 || s < 0 || st < 0) {
      _msg('সব তথ্য সঠিকভাবে লিখুন');
      return;
    }

    widget.store.products.add(Product(name: n, buyPrice: b, sellPrice: s, stock: st));
    await widget.store.save();
    name.clear(); buy.clear(); sell.clear(); stock.clear();
    _msg('পণ্য যোগ হয়েছে');
  }

  void _msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  void dispose() { name.dispose(); buy.dispose(); sell.dispose(); stock.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.store,
        builder: (_, __) => Scaffold(
          appBar: AppBar(title: const Text('পণ্য ব্যবস্থাপনা')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('নতুন পণ্য যোগ করুন', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 14),
              _field(name, 'পণ্যের নাম', 'যেমন: চাল', TextInputType.text),
              _field(buy, 'ক্রয়মূল্য', 'যেমন: 60', TextInputType.number),
              _field(sell, 'বিক্রয়মূল্য', 'যেমন: 75', TextInputType.number),
              _field(stock, 'স্টক', 'যেমন: 50', TextInputType.number),
              const SizedBox(height: 4),
              FilledButton.icon(onPressed: add, icon: const Icon(Icons.add), label: const Text('পণ্য যোগ করুন')),
              const SizedBox(height: 25),
              const Text('পণ্যের তালিকা', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...widget.store.products.asMap().entries.map((e) {
                final p = e.value;
                return Card(
                  child: ListTile(
                    title: Text(p.name),
                    subtitle: Text('ক্রয়: ৳${p.buyPrice.toStringAsFixed(0)} | বিক্রি: ৳${p.sellPrice.toStringAsFixed(0)}\nস্টক: ${p.stock}'),
                    isThreeLine: true,
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        widget.store.products.removeAt(e.key);
                        await widget.store.save();
                      },
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      );

  Widget _field(TextEditingController c, String label, String hint, TextInputType type) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: TextField(
          controller: c,
          keyboardType: type,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
        ),
      );
}

class SalesPage extends StatefulWidget {
  final Store store;
  const SalesPage({super.key, required this.store});

  @override
  State<SalesPage> createState() => _SalesPageState();
}

class _SalesPageState extends State<SalesPage> {
  int selected = -1;
  final qty = TextEditingController();

  Future<void> sell() async {
    if (selected < 0 || selected >= widget.store.products.length) {
      _msg('একটি পণ্য নির্বাচন করুন');
      return;
    }
    final q = int.tryParse(qty.text.trim());
    if (q == null || q <= 0) { _msg('সঠিক পরিমাণ লিখুন'); return; }

    final p = widget.store.products[selected];
    if (q > p.stock) { _msg('পর্যাপ্ত স্টক নেই'); return; }

    final amount = p.sellPrice * q;
    final profit = (p.sellPrice - p.buyPrice) * q;
    p.stock -= q;
    widget.store.sales.add(Sale(
      productName: p.name,
      quantity: q,
      amount: amount,
      profit: profit,
      date: DateTime.now().toIso8601String(),
    ));
    await widget.store.save();
    qty.clear();
    _msg('বিক্রি সফল হয়েছে');
  }

  void _msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  void dispose() { qty.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.store,
        builder: (_, __) => Scaffold(
          appBar: AppBar(title: const Text('পণ্য বিক্রি')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('পণ্য নির্বাচন করুন', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              if (widget.store.products.isEmpty)
                const Padding(padding: EdgeInsets.all(30), child: Center(child: Text('আগে পণ্য যোগ করুন'))),
              ...widget.store.products.asMap().entries.map((e) {
                final i = e.key; final p = e.value;
                return Card(
                  child: ListTile(
                    onTap: () => setState(() => selected = i),
                    title: Text(p.name),
                    subtitle: Text('দাম: ৳${p.sellPrice.toStringAsFixed(0)} | স্টক: ${p.stock}'),
                    trailing: selected == i ? const Icon(Icons.check, color: Colors.green) : null,
                  ),
                );
              }),
              const SizedBox(height: 12),
              TextField(
                controller: qty,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'পরিমাণ', hintText: 'যেমন: 5', border: OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(onPressed: sell, icon: const Icon(Icons.shopping_cart), label: const Text('বিক্রি করুন')),
            ],
          ),
        ),
      );
}

class DuePage extends StatefulWidget {
  final Store store;
  const DuePage({super.key, required this.store});

  @override
  State<DuePage> createState() => _DuePageState();
}

class _DuePageState extends State<DuePage> {
  final name = TextEditingController();
  final due = TextEditingController();

  Future<void> addDue() async {
    final n = name.text.trim();
    final d = double.tryParse(due.text.trim());
    if (n.isEmpty || d == null || d <= 0) { _msg('সঠিক তথ্য লিখুন'); return; }

    final existing = widget.store.customers.indexWhere((c) => c.name == n);
    if (existing >= 0) {
      widget.store.customers[existing].due += d;
    } else {
      widget.store.customers.add(Customer(name: n, due: d));
    }
    await widget.store.save();
    name.clear(); due.clear();
    _msg('বাকি যোগ হয়েছে');
  }

  Future<void> pay(int i) async {
    final c = widget.store.customers[i];
    final controller = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('${c.name} - পরিশোধ'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'কত টাকা দিলেন?', border: OutlineInputBorder()),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('বাতিল')),
          FilledButton(
            onPressed: () {
              final x = double.tryParse(controller.text.trim());
              if (x == null || x <= 0 || x > c.due) return;
              Navigator.pop(context, x);
            },
            child: const Text('পরিশোধ'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (amount == null) return;
    c.due -= amount;
    await widget.store.save();
    _msg('পরিশোধ গ্রহণ করা হয়েছে');
  }

  void _msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  void dispose() { name.dispose(); due.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: widget.store,
        builder: (_, __) => Scaffold(
          appBar: AppBar(title: const Text('বাকি খাতা')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(children: [
                  const Text('মোট বাকি', style: TextStyle(fontSize: 18)),
                  Text('৳ ${widget.store.totalDue.toStringAsFixed(0)}',
                      style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Colors.red)),
                ]),
              )),
              const SizedBox(height: 20),
              const Text('নতুন বাকি যোগ করুন', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              TextField(controller: name, textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'গ্রাহকের নাম', hintText: 'যেমন: রহিম', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              TextField(controller: due, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'বাকি টাকা', hintText: 'যেমন: 500', border: OutlineInputBorder())),
              const SizedBox(height: 10),
              FilledButton.icon(onPressed: addDue, icon: const Icon(Icons.add), label: const Text('বাকি যোগ করুন')),
              const SizedBox(height: 25),
              const Text('বাকির তালিকা', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...widget.store.customers.asMap().entries.map((e) {
                final c = e.value;
                return Card(
                  child: ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.person)),
                    title: Text(c.name),
                    subtitle: Text('বাকি: ৳${c.due.toStringAsFixed(0)}',
                        style: const TextStyle(color: Colors.red)),
                    trailing: c.due > 0
                        ? IconButton(icon: const Icon(Icons.payments, color: Colors.green), onPressed: () => pay(e.key))
                        : const Icon(Icons.check_circle, color: Colors.green),
                  ),
                );
              }),
            ],
          ),
        ),
      );
}

class ReportPage extends StatelessWidget {
  final Store store;
  const ReportPage({super.key, required this.store});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: store,
        builder: (_, __) => Scaffold(
          appBar: AppBar(title: const Text('ব্যবসার রিপোর্ট')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('সার্বিক হিসাব', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              _r('মোট বিক্রি', store.totalSales, Colors.blue, Icons.shopping_cart),
              _r('মোট লাভ', store.totalProfit, Colors.green, Icons.trending_up),
              _r('মোট বাকি', store.totalDue, Colors.red, Icons.people),
              Card(child: ListTile(
                leading: const Icon(Icons.inventory_2, color: Colors.orange),
                title: const Text('মোট পণ্য'),
                trailing: Text('${store.products.length}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              )),
              const SizedBox(height: 20),
              const Text('পণ্যভিত্তিক রিপোর্ট', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              ...store.products.map((p) {
                int q = 0; double a = 0; double pr = 0;
                for (final s in store.sales) {
                  if (s.productName == p.name) { q += s.quantity; a += s.amount; pr += s.profit; }
                }
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(15),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Text('বিক্রি হয়েছে: $q টি'),
                      Text('বিক্রির টাকা: ৳${a.toStringAsFixed(0)}'),
                      Text('লাভ: ৳${pr.toStringAsFixed(0)}',
                          style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
                      Text('বর্তমান স্টক: ${p.stock}'),
                    ]),
                  ),
                );
              }),
            ],
          ),
        ),
      );

  Widget _r(String t, double v, Color c, IconData i) => Card(
        child: ListTile(
          leading: CircleAvatar(child: Icon(i, color: c)),
          title: Text(t),
          trailing: Text('৳ ${v.toStringAsFixed(0)}',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: c)),
        ),
      );
}

class BackupPage extends StatefulWidget {
  final Store store;
  const BackupPage({super.key, required this.store});

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  bool busy = false;

  Future<void> backup() async {
    setState(() => busy = true);
    try {
      final path = await widget.store.backupToFile();
      await SharePlus.instance.share(
        ShareParams(
          text: 'আমার দোকান - ডাটা ব্যাকআপ',
          files: [XFile(path)],
        ),
      );
    } catch (e) {
      _msg('ব্যাকআপ করা যায়নি: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> restore() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('ডাটা ফিরিয়ে আনবেন?'),
        content: const Text('ব্যাকআপ ফাইলের ডাটা বর্তমান ডাটার জায়গায় বসবে। আগে বর্তমান ডাটার ব্যাকআপ রাখুন।'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('না')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('হ্যাঁ')),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => busy = true);
    try {
      await widget.store.restoreFromFile();
      _msg('ডাটা সফলভাবে ফিরিয়ে আনা হয়েছে');
    } catch (e) {
      _msg('Restore হয়নি: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> clear() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('সব ডাটা মুছবেন?'),
        content: const Text('এই কাজটি করলে পণ্য, বিক্রি ও বাকি—সব মুছে যাবে।'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('না')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('মুছুন')),
        ],
      ),
    );
    if (ok == true) {
      await widget.store.clearAll();
      _msg('সব ডাটা মুছে দেওয়া হয়েছে');
    }
  }

  void _msg(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ব্যাকআপ ও ডাটা')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Icon(Icons.cloud_done, size: 70, color: Colors.blue),
            const SizedBox(height: 10),
            const Text('ডাটা নিরাপদ রাখুন',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            const Text(
              'মোবাইল বদলানোর আগে ব্যাকআপ নিন। ব্যাকআপ ফাইল অন্য মোবাইলে নিয়ে Restore করলে হিসাব ফিরে পাবেন।',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 25),
            FilledButton.icon(
              onPressed: busy ? null : backup,
              icon: const Icon(Icons.download),
              label: const Text('ব্যাকআপ ফাইল তৈরি ও শেয়ার করুন'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: busy ? null : restore,
              icon: const Icon(Icons.upload_file),
              label: const Text('ব্যাকআপ ফাইল থেকে ডাটা ফিরিয়ে আনুন'),
            ),
            const SizedBox(height: 25),
            const Divider(),
            const SizedBox(height: 10),
            Text('বর্তমান ডাটা: ${widget.store.products.length} পণ্য • ${widget.store.sales.length} বিক্রি • ${widget.store.customers.length} গ্রাহক',
                textAlign: TextAlign.center),
            const SizedBox(height: 25),
            TextButton.icon(
              onPressed: busy ? null : clear,
              icon: const Icon(Icons.delete_forever, color: Colors.red),
              label: const Text('সব ডাটা মুছে দিন', style: TextStyle(color: Colors.red)),
            ),
            if (busy) const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
        ),
      );
}
