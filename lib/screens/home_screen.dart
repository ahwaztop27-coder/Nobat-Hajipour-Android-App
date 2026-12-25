import 'package:flutter/material.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../core/api.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Map<String, dynamic> config = {};
  bool loading = true;
  bool sending = false;
  String? error;
  final name = TextEditingController();
  final phone = TextEditingController();
  final address = TextEditingController();
  final desc = TextEditingController();
  final manualBrand = TextEditingController();
  List<_Day> days = [];
  String? dateRaw;
  String? service;
  String? device;
  String? brand;
  String? hour;
  List<String> booked = [];
  int nextNumber = 1;
  List<String> hours = [];

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { name.dispose(); phone.dispose(); address.dispose(); desc.dispose(); manualBrand.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { loading = true; error = null; });
    try {
      final c = await Api.instance.getPublicConfig();
      final limit = int.tryParse('${c['days_limit'] ?? 6}') ?? 6;
      final today = Jalali.now();
      final d = List.generate(limit.clamp(1, 30).toInt(), (i) {
        final j = today.add(days: i);
        final date = '${j.year.toString().padLeft(4, '0')}/${j.month.toString().padLeft(2, '0')}/${j.day.toString().padLeft(2, '0')}';
        return _Day(date, date);
      });
      final start = _minutes('${c['work_start'] ?? '09:00'}');
      final end = _minutes('${c['work_end'] ?? '21:00'}');
      final step = (int.tryParse('${c['time_step'] ?? c['slot_interval'] ?? 1}') ?? 1).clamp(1, 12) * 60;
      final hs = <String>[];
      for (var m = start; m <= end; m += step) { hs.add('${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}'); }
      if (!mounted) return;
      setState(() { config = c; days = d; dateRaw = d.first.raw; hours = hs; service = null; device = null; brand = null; hour = null; loading = false; });
      await _refreshQueue();
    } catch (e) { if (mounted) setState(() { error = e.toString(); loading = false; }); }
  }

  int _minutes(String s) { final p = s.split(':'); if (p.length != 2) return 9 * 60; return (int.tryParse(p[0]) ?? 9) * 60 + (int.tryParse(p[1]) ?? 0); }
  List<Map<String, dynamic>> get services => (config['services_hierarchy'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  Map<String, dynamic>? get selectedService { for (final s in services) { if (s['title'] == service) return s; } return null; }
  List<Map<String, dynamic>> get devices => (selectedService?['devices'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  Map<String, dynamic>? get selectedDevice { for (final d in devices) { if (d['name'] == device) return d; } return null; }
  List<Map<String, dynamic>> get brands => (selectedDevice?['brands'] as List? ?? []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();

  Future<void> _refreshQueue() async {
    if (dateRaw == null) return;
    try {
      final q = await Api.instance.getQueue(dateRaw!);
      if (!mounted) return;
      setState(() { booked = (q['booked_times'] as List? ?? []).map((e) => e.toString()).toList(); nextNumber = int.tryParse('${q['next_number'] ?? 1}') ?? 1; });
    } catch (_) { }
  }

  Future<void> _submit() async {
    if (name.text.trim().isEmpty || !RegExp(r'^09\d{9}$').hasMatch(phone.text.trim())) { _toast('نام و شماره موبایل معتبر را وارد کنید.'); return; }
    if (service == null || device == null || dateRaw == null || hour == null) { _toast('خدمت، دستگاه، تاریخ و ساعت را انتخاب کنید.'); return; }
    if (booked.contains(hour)) { _toast('این ساعت قبلاً رزرو شده است.'); return; }
    final chosenBrand = brand == '__manual__' ? manualBrand.text.trim() : (brand ?? '');
    if (brand == '__manual__' && chosenBrand.isEmpty) { _toast('نام برند را وارد کنید.'); return; }
    final day = days.firstWhere((d) => d.raw == dateRaw);
    final payload = <String, dynamic>{
      'name': name.text.trim(), 'phone': phone.text.trim(), 'address': address.text.trim(),
      'request': service, 'device': device, 'brand': chosenBrand,
      'desc': (selectedService?['show_problem_desc'] == true) ? (desc.text.trim().isEmpty ? 'ندارد' : desc.text.trim()) : 'ندارد',
      'date': day.label, 'date_raw': dateRaw, 'time': hour, 'hour_val': hour,
    };
    setState(() => sending = true);
    try {
      final result = await Api.instance.createBooking(payload);
      if (!mounted) return;
      setState(() => sending = false);
      if (result['status'] == 'ok') {
        await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF16856F), size: 48),
          title: const Text('نوبت با موفقیت ثبت شد'),
          content: Text('درخواست شما ثبت شد. شماره نوبت: $nextNumber\nتاریخ: ${day.label}\nساعت: $hour'),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('متوجه شدم'))],
        ));
        name.clear(); phone.clear(); address.clear(); desc.clear(); manualBrand.clear();
        setState(() { service = null; device = null; brand = null; hour = null; });
        await _refreshQueue();
      }
    } catch (e) { if (mounted) { setState(() => sending = false); _toast(e.toString()); } }
  }

  void _toast(String s) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s), behavior: SnackBarBehavior.floating));
  @override
  Widget build(BuildContext context) {
    final title = (config['site_title'] ?? 'نوبت‌دهی خدمات فنی').toString();
    return Scaffold(
      appBar: AppBar(title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)), const Text('رزرو آسان و سریع خدمات', style: TextStyle(fontSize: 11, color: Colors.black54))]), actions: [IconButton(tooltip: 'بارگذاری مجدد', onPressed: loading ? null : _load, icon: const Icon(Icons.refresh_rounded))]),
      body: loading ? const Center(child: CircularProgressIndicator()) : error != null ? _errorView() : RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 28), children: [
        _hero(title), const SizedBox(height: 18),
        _sectionTitle('ثبت درخواست نوبت', 'اطلاعات زیر را با دقت تکمیل کنید'), const SizedBox(height: 12),
        _card(children: [
          _fieldTitle('نام و نام خانوادگی'), TextField(controller: name, textInputAction: TextInputAction.next, decoration: const InputDecoration(hintText: 'مثلاً علی محمدی', prefixIcon: Icon(Icons.person_outline))),
          const SizedBox(height: 14), _fieldTitle('شماره موبایل'), TextField(controller: phone, keyboardType: TextInputType.phone, maxLength: 11, decoration: const InputDecoration(hintText: '09xxxxxxxxx', counterText: '', prefixIcon: Icon(Icons.phone_android))),
          const SizedBox(height: 14), _fieldTitle('نشانی محل خدمت'), TextField(controller: address, maxLines: 2, decoration: const InputDecoration(hintText: 'استان، شهر، خیابان و پلاک', prefixIcon: Icon(Icons.location_on_outlined))),
        ]), const SizedBox(height: 14),
        _card(children: [
          _fieldTitle('نوع خدمت'), DropdownButtonFormField<String>(value: service, isExpanded: true, hint: const Text('انتخاب خدمت'), items: services.map((s) => DropdownMenuItem(value: s['title']?.toString(), child: Text(s['title']?.toString() ?? ''))).toList(), onChanged: (v) => setState(() { service = v; device = null; brand = null; })),
          if (service != null) ...[const SizedBox(height: 14), _fieldTitle('نوع دستگاه'), DropdownButtonFormField<String>(value: device, isExpanded: true, hint: const Text('انتخاب دستگاه'), items: devices.map((d) => DropdownMenuItem(value: d['name']?.toString(), child: Text(d['name']?.toString() ?? ''))).toList(), onChanged: (v) => setState(() { device = v; brand = null; }))],
          if (device != null && brands.isNotEmpty) ...[const SizedBox(height: 14), _fieldTitle('برند دستگاه'), DropdownButtonFormField<String>(value: brand, isExpanded: true, hint: const Text('انتخاب برند'), items: [...brands.map((b) => DropdownMenuItem(value: b['name']?.toString(), child: Text(b['name']?.toString() ?? ''))), if (config['allow_manual_brand'] == true) const DropdownMenuItem(value: '__manual__', child: Text('سایر / ورود دستی'))], onChanged: (v) => setState(() => brand = v)), if (brand != null && brand == '__manual__') ...[const SizedBox(height: 10), TextField(controller: manualBrand, decoration: const InputDecoration(hintText: 'نام برند را وارد کنید'))]],
          if (selectedService?['show_problem_desc'] == true) ...[const SizedBox(height: 14), _fieldTitle('شرح خرابی'), TextField(controller: desc, maxLines: 3, decoration: const InputDecoration(hintText: 'توضیحات تکمیلی درباره مشکل دستگاه'))],
        ]), const SizedBox(height: 14),
        _card(children: [
          _fieldTitle('انتخاب تاریخ مراجعه'), const SizedBox(height: 8), SizedBox(height: 88, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: days.length, separatorBuilder: (_, __) => const SizedBox(width: 8), itemBuilder: (_, i) { final d = days[i]; final active = d.raw == dateRaw; return InkWell(onTap: () { setState(() { dateRaw = d.raw; hour = null; booked = []; }); _refreshQueue(); }, borderRadius: BorderRadius.circular(16), child: Container(width: 106, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: active ? const Color(0xFF176B63) : const Color(0xFFF4F7F6), borderRadius: BorderRadius.circular(16), border: Border.all(color: active ? const Color(0xFF176B63) : const Color(0xFFE5ECEA))), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Text(i == 0 ? 'امروز' : i == 1 ? 'فردا' : d.label.split('/').last, style: TextStyle(color: active ? Colors.white : Colors.black54, fontSize: 11)), const SizedBox(height: 5), Text(d.raw, style: TextStyle(color: active ? Colors.white : Colors.black87, fontWeight: FontWeight.bold, fontSize: 13))]))); })),
          const SizedBox(height: 18), _fieldTitle('انتخاب ساعت'), Wrap(spacing: 8, runSpacing: 8, children: hours.map((h) { final disabled = booked.contains(h); final active = hour == h; return ChoiceChip(label: Text(h, textDirection: TextDirection.ltr), selected: active, onSelected: disabled ? null : (_) => setState(() => hour = h), avatar: disabled ? const Icon(Icons.block, size: 14) : null, selectedColor: const Color(0xFFD8EEE9), backgroundColor: Colors.white); }).toList()),
          const SizedBox(height: 10), Text('ظرفیت تکمیل‌شده: ${booked.length}  •  نوبت بعدی: $nextNumber', style: const TextStyle(fontSize: 12, color: Colors.black54)),
        ]), const SizedBox(height: 20),
        SizedBox(height: 54, child: FilledButton.icon(onPressed: sending ? null : _submit, icon: sending ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : const Icon(Icons.event_available_rounded), label: Text(sending ? 'در حال ثبت...' : 'ثبت نوبت', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)))),
      ])),
    );
  }

  Widget _errorView() => Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [const Icon(Icons.cloud_off_outlined, size: 52, color: Colors.blueGrey), const SizedBox(height: 12), Text(error!, textAlign: TextAlign.center), const SizedBox(height: 14), FilledButton(onPressed: _load, child: const Text('تلاش مجدد')), const Text('در صورت ادامه مشکل، اتصال اینترنت گوشی را بررسی کنید.', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, fontSize: 12))])));
  Widget _hero(String title) => Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF155E57), Color(0xFF268A79)], begin: Alignment.topRight, end: Alignment.bottomLeft), borderRadius: BorderRadius.circular(24)), child: Row(children: [Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('خدمات فنی، بدون انتظار', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.w900)), const SizedBox(height: 7), Text((config['welcome_msg'] ?? 'زمان مناسب خود را انتخاب کنید').toString(), style: const TextStyle(color: Colors.white70, fontSize: 12)), const SizedBox(height: 13), const Row(children: [Icon(Icons.verified_rounded, color: Color(0xFFBFE8D8), size: 16), SizedBox(width: 5), Text('رزرو آنلاین و سریع', style: TextStyle(color: Colors.white, fontSize: 11))])])), const SizedBox(width: 10), const CircleAvatar(radius: 34, backgroundColor: Colors.white24, child: Icon(Icons.home_repair_service_rounded, size: 38, color: Colors.white))]));
  Widget _sectionTitle(String t, String sub) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900)), const SizedBox(height: 4), Text(sub, style: const TextStyle(color: Colors.black54, fontSize: 12))]);
  Widget _card({required List<Widget> children}) => Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)));
  Widget _fieldTitle(String s) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(s, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)));
}

class _Day { final String raw; final String label; _Day(this.raw, this.label); }
