// main.dart
import 'dart:convert'; // JSON işleme için
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http; // API isteği için
import 'package:intl/intl.dart'; // Sayı formatlama için

// -----------------------------------------------------------------------------
// !!! DİKKAT: EN ÖNEMLİ KISIM !!!
// API Sunucunuzun (api_sunucu.py) çalıştığı bilgisayarın IP adresini buraya yazın.
//
// SENARYO 1: Sanal Telefonda (Android Emulator) test ediyorsanız:
// const String API_BASE_URL = 'http://10.0.2.2:8000';
//
// SENARYO 2: Gerçek telefonu (USB veya Wi-Fi) bağladıysanız:
// Bilgisayarınızın yerel IP adresini (ipconfig komutuyla bulduğunuz) yazın:
// Örnek:
const String API_BASE_URL = 'http://192.168.1.11:8000';
//
// '127.0.0.1' VEYA 'localhost' KULLANMAYIN, ÇALIŞMAZ.
// -----------------------------------------------------------------------------

void main() {
  runApp(const CiroApp());
}

// TL formatlama yardımcısı
String formatTL(double tutar) {
  final format = NumberFormat.currency(
    locale: 'tr_TR',
    symbol: '₺',
    decimalDigits: 2,
  );
  return format.format(tutar);
}

class CiroApp extends StatelessWidget {
  const CiroApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Canlı Ciro Takibi',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.indigo,
        scaffoldBackgroundColor: const Color(0xFFf7f7fa),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF003166), // 7.py'deki renge benzer
          elevation: 0,
        ),
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<SubeVerisi> _subeVerileri = [];
  bool _isLoading = true;
  String? _hataMesaji;
  String _guncellemeZamani = "";

  @override
  void initState() {
    super.initState();
    _fetchCiro(); // Uygulama açıldığında veriyi çek
  }

  // API'den veriyi çeken ana fonksiyon
  Future<void> _fetchCiro() async {
    // Yenileme yaparken eski veriyi ve hatayı temizle
    setState(() {
      _isLoading = true;
      _hataMesaji = null;
    });

    try {
      final response = await http.get(
        Uri.parse('$API_BASE_URL/api/gunluk-ciro'),
        // 7.py'deki gibi 15 saniye timeout ekleyelim
        headers: {'Connection': 'keep-alive'},
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        // Gelen JSON'ı (UTF-8) işle
        final data = json.decode(utf8.decode(response.bodyBytes));
        
        // "sube_verileri" listesini al
        final List<dynamic> verilerListesi = data['sube_verileri'];

        setState(() {
          _subeVerileri = verilerListesi
              .map((json) => SubeVerisi.fromJson(json))
              .toList();
          
          // API'den gelen güncelleme zamanını formatla
          _guncellemeZamani = DateFormat('dd.MM.yyyy HH:mm:ss').format(
            DateTime.parse(data['guncelleme_zamani'])
          );
        });
      } else {
        // Sunucu 200 dışında bir kod dönerse
        setState(() {
          _hataMesaji = 'Sunucu hatası: ${response.statusCode}';
        });
      }
    } catch (e) {
      // Ağ hatası, timeout veya IP adresi yanlışsa
      setState(() {
        _hataMesaji = 'Bağlantı hatası: $e \n\nIP adresinizi kontrol edin: \n$API_BASE_URL';
      });
    } finally {
      // Yükleme bitti
      setState(() {
        _isLoading = false;
      });
    }
  }

  // Arayüzü (UI) oluşturan fonksiyon
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Canlı Şube Ciroları'),
        actions: [
          // Tıpkı 7.py'deki "YENİLE" butonu gibi
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchCiro, // Veriyi yeniden çek
          ),
        ],
      ),
      body: _buildBody(), // Gövdeyi oluşturan fonksiyonu çağır
      bottomNavigationBar: _buildToplamPanel(), // Alt toplam paneli
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      // 1. Durum: Yükleniyor...
      return const Center(child: CircularProgressIndicator());
    }

    if (_hataMesaji != null) {
      // 2. Durum: Hata oluştu
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(
            'Hata: $_hataMesaji',
            style: const TextStyle(color: Colors.red, fontSize: 16),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    // 3. Durum: Veri başarıyla yüklendi
    return ListView.builder(
      itemCount: _subeVerileri.length,
      itemBuilder: (context, index) {
        final sube = _subeVerileri[index];
        
        // 7.py'deki "durum" kontrolü (Bağlantı hatası olan şube)
        if (sube.durum == "basarisiz") {
          return Card(
            color: Colors.red[50],
            margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: ListTile(
              leading: const Icon(Icons.error, color: Colors.red),
              title: Text(sube.subeAdi, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(
                'Bağlanılamadı: ${sube.hataMesaji}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          );
        }

        // Başarılı şubeler için normal görünüm
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          elevation: 1,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            // ŞUBE ADI
            title: Text(
              sube.subeAdi,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: Color(0xFF003166)),
            ),
            // NET CİRO (Ana rakam, sağda)
            trailing: Text(
              formatTL(sube.netCiro),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            // Alt bilgiler (Yemek Çeki, İade, Fiş Sayısı)
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Row(
                  children: [
                    _buildInfoChip('Yemek Çeki', formatTL(sube.yemekCeki), Colors.green),
                    const SizedBox(width: 8),
                    _buildInfoChip('İade', formatTL(sube.iadeToplam), Colors.red),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Fiş: ${sube.fisSayisi} adet  |  Ort: ${formatTL(sube.fisOrtalamasi)}',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Alt toplam panelini oluşturan fonksiyon
  Widget _buildToplamPanel() {
    if (_isLoading || _hataMesaji != null || _subeVerileri.isEmpty) {
      return const SizedBox.shrink(); // Yüklenirken veya hata varken alt paneli gizle
    }

    // 7.py'deki gibi GENEL TOPLAM hesaplamaları
    double toplamNet = 0;
    double toplamYemek = 0;
    double toplamIade = 0;
    int toplamFis = 0;

    // Sadece başarılı olan ve iadesi düşülen şubeleri hesaba kat
    final iadeDusulmeyecekIpListesi = [
      "88.248.250.119", // ATAKENT-1
      "78.187.211.226", // DENİZEVLERİ
      "78.187.127.9",   // DURUŞEHİR
    ];

    for (var sube in _subeVerileri.where((s) => s.durum == "basarili")) {
      toplamNet += sube.netCiro;
      toplamYemek += sube.yemekCeki;
      toplamFis += sube.fisSayisi;
      
      // 7.py'deki mantık: İade sadece standart şubeler için toplama eklenir
      // (Mobil uygulamada IP yok, bu yüzden JSON'a IP eklemek gerekirdi,
      // şimdilik isme göre basit bir kontrol yapıyoruz)
      if (!iadeDusulmeyecekIpListesi.contains(sube.ip)) { // Normalde IP ile yapılır
          toplamIade += sube.iadeToplam;
      }
    }
    
    double toplamOrt = (toplamFis > 0) ? (toplamNet / toplamFis) : 0;

    return Container(
      padding: const EdgeInsets.all(12.0).copyWith(bottom: 24.0), // Güvenli alan için
      decoration: BoxDecoration(
        color: const Color(0xFFe3ebf9), // 7.py'deki toplam satırı rengi
        border: Border(top: BorderSide(color: Colors.grey[300]!)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'GENEL TOPLAM',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF003166)),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Toplam Net Ciro:', style: const TextStyle(fontSize: 15)),
              Text(formatTL(toplamNet), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Toplam Yemek Çeki:', style: const TextStyle(fontSize: 14, color: Colors.black87)),
              Text(formatTL(toplamYemek), style: const TextStyle(fontSize: 14)),
            ],
          ),
           const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Toplam İade (Standart Şubeler):', style: const TextStyle(fontSize: 14, color: Colors.black87)),
              Text(formatTL(toplamIade), style: const TextStyle(fontSize: 14)),
            ],
          ),
          const SizedBox(height: 4),
           Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Toplam Fiş: ${toplamFis} adet', style: const TextStyle(fontSize: 14, color: Colors.black87)),
              Text('Genel Ort: ${formatTL(toplamOrt)}', style: const TextStyle(fontSize: 14)),
            ],
          ),
          const SizedBox(height: 8),
          Center(
            child: Text(
              'Son Güncelleme: $_guncellemeZamani',
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
          )
        ],
      ),
    );
  }

  // Küçük bilgi etiketleri için yardımcı
  Widget _buildInfoChip(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(color: color.darken(0.2), fontWeight: FontWeight.w500, fontSize: 13),
      ),
    );
  }
}

// Renkleri koyulaştırmak için küçük bir eklenti
extension ColorDarken on Color {
  Color darken([double amount = .1]) {
    assert(amount >= 0 && amount <= 1);
    final hsl = HSLColor.fromColor(this);
    final hslDark = hsl.withLightness((hsl.lightness - amount).clamp(0.0, 1.0));
    return hslDark.toColor();
  }
}


// -----------------------------------------------------------------------------
// JSON Verisini Dart Sınıfına (Class) Dönüştüren Model
// Bu, API'den gelen JSON'ı okuyabilmek içindir.
// -----------------------------------------------------------------------------
class SubeVerisi {
  final String subeAdi;
  final double netCiro;
  final double yemekCeki;
  final double iadeToplam;
  final int fisSayisi;
  final double fisOrtalamasi;
  final String durum;
  final String hataMesaji;
  final String? ip; // IP'yi de almak için (toplam iade hesabı için)

  SubeVerisi({
    required this.subeAdi,
    required this.netCiro,
    required this.yemekCeki,
    required this.iadeToplam,
    required this.fisSayisi,
    required this.fisOrtalamasi,
    required this.durum,
    required this.hataMesaji,
    this.ip,
  });

  // JSON'dan SubeVerisi nesnesine dönüştüren fabrika metodu
  factory SubeVerisi.fromJson(Map<String, dynamic> json) {
    return SubeVerisi(
      subeAdi: json['sube_adi'] ?? 'Bilinmeyen Şube',
      netCiro: (json['net_ciro'] as num? ?? 0.0).toDouble(),
      yemekCeki: (json['yemek_ceki_toplam'] as num? ?? 0.0).toDouble(),
      iadeToplam: (json['iade_toplam'] as num? ?? 0.0).toDouble(),
      fisSayisi: (json['fis_sayisi'] as num? ?? 0).toInt(),
      fisOrtalamasi: (json['fis_ortalamasi'] as num? ?? 0.0).toDouble(),
      durum: json['durum'] ?? 'basarisiz',
      hataMesaji: json['hata_mesaji'] ?? 'Veri yok',
      // Not: API kodunu (api_sunucu.py) "ip" de döndürecek şekilde 
      // güncellemek, iade hesabını %100 doğru yapar.
      // Şimdilik isme göre yaptık.
      ip: json['ip'], 
    );
  }
}