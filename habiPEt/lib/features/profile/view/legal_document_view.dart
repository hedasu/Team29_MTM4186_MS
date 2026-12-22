import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

enum LegalDocumentType { kvkk, privacyPolicy }

class LegalDocumentView extends StatelessWidget {
  final LegalDocumentType type;

  const LegalDocumentView({super.key, required this.type});

  @override
  Widget build(BuildContext context) {
    final isKvkk = type == LegalDocumentType.kvkk;
    final title = isKvkk ? 'KVKK Aydınlatma Metni' : 'Gizlilik Politikası';
    final sections = isKvkk ? _kvkkSections : _privacySections;

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const _AcademicDraftNotice(),
            const SizedBox(height: 16),
            ...sections.map((section) => _LegalSectionCard(section: section)),
            const SizedBox(height: 12),
            Text(
              'Son taslak güncelleme: [Tarih] • Sürüm: Akademik Taslak 1.0',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).textTheme.bodySmall?.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegalSection {
  final String heading;
  final String body;

  const _LegalSection(this.heading, this.body);
}

class _AcademicDraftNotice extends StatelessWidget {
  const _AcademicDraftNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accentGold.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accentGold.withValues(alpha: 0.45)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: AppColors.accentGold),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Akademik Proje Taslağı: Bu metin eğitim/proje amaçlı hazırlanmış taslak bir bilgilendirmedir ve hukuki danışmanlık niteliği taşımaz. Gerçek yayına alınmadan önce yetkili hukuk danışmanı tarafından gözden geçirilmeli ve köşeli parantez içindeki alanlar doldurulmalıdır.',
              style: TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegalSectionCard extends StatelessWidget {
  final _LegalSection section;

  const _LegalSectionCard({required this.section});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                section.heading,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                section.body,
                style: const TextStyle(fontSize: 13, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const List<_LegalSection> _kvkkSections = [
  _LegalSection(
    '1. Veri Sorumlusu Bilgileri',
    '6698 sayılı Kişisel Verilerin Korunması Kanunu (KVKK) kapsamında veri sorumlusu bilgileri proje yayını öncesinde tanımlanacaktır:\n'
        '• Veri Sorumlusu: [Üniversite / Kurum / Proje Ekibi Adı]\n'
        '• Adres: [Resmi Adres Bilgisi]\n'
        '• İletişim / Başvuru E-postası: [Veri Sorumlusu E-posta Adresi]',
  ),
  _LegalSection(
    '2. İşlenen Kişisel Veriler',
    'habiPEt uygulaması kapsamında kullanıcı tarafından sağlanan ve uygulama kullanımıyla oluşan aşağıdaki veriler işlenmektedir:\n'
        '• Kimlik ve Hesap Bilgileri: Firebase kullanıcı kimliği (UID), ad, soyad, e-posta adresi.\n'
        '• İsteğe Bağlı Profil Bilgileri: Cinsiyet ve doğum tarihi (kullanıcı tarafından isteğe bağlı olarak paylaşılır).\n'
        '• Uygulama İçi İlerleme Verileri: Alışkanlıklar, tamamlanma tarihleri (takvim geçmişi), evcil hayvan bilgileri ve XP, rozetler, jeton bakiyesi, market/dolap envanteri ve uygulama içi bildirim/ses tercihleri.\n'
        '• Şifreler hiçbir yerel dosyada, tarayıcı depolamasında veya Cloud Firestore veritabanında saklanmaz; kimlik doğrulama Firebase Authentication tarafından yürütülür.',
  ),
  _LegalSection(
    '3. Kişisel Verilerin İşlenme Amaçları',
    'Toplanan veriler yalnızca kullanıcı hesabının oluşturulması ve yönetilmesi, alışkanlık takibi ve oyunlaştırma ilerlemesinin cihazlar arasında kalıcı olarak saklanması, şifre sıfırlama taleplerinin yürütülmesi ve uygulama deneyiminin iyileştirilmesi amacıyla işlenir.',
  ),
  _LegalSection(
    '4. Verilerin Aktarılması ve Saklama Altyapısı',
    'Veriler, Google Firebase (Firebase Authentication ve Cloud Firestore) bulut altyapısı üzerinde barındırılır. Yurt dışına veri aktarımı ve sunucu lokasyonu ile ilgili resmi aydınlatma ve açık rıza metinleri [Hukuk Birimi / Danışman] tarafından tamamlanmalıdır.',
  ),
  _LegalSection(
    '5. İlgili Kişinin Hakları (KVKK Madde 11)',
    'Kullanıcılar KVKK\'nın 11. maddesi uyarınca verilerinin işlenip işlenmediğini öğrenme, düzeltilmesini veya silinmesini talep etme ve diğer yasal haklarını kullanma hakkına sahiptir. Başvuru kanalı: [Başvuru E-posta / Adres Bilgisi].',
  ),
];

const List<_LegalSection> _privacySections = [
  _LegalSection(
    '1. Genel Bilgilendirme',
    'Bu Gizlilik Politikası taslağı, habiPEt akademik proje uygulaması kapsamında kullanıcı verilerinin nasıl toplandığını, saklandığını ve korunduğunu özetlemektedir.\n'
        '• Proje Sahibi / Ekip: [Üniversite / Proje Ekibi Adı]\n'
        '• İletişim: [İletişim E-posta Adresi]',
  ),
  _LegalSection(
    '2. Güvenlik ve Erişim Kontrolü',
    '• Her kullanıcının verileri Cloud Firestore güvenlik kuralları ile yalnızca kendi Firebase UID\'si altında erişime açıktır.\n'
        '• "Beni Hatırla" özelliği etkinleştirildiğinde yerel depolamada yalnızca e-posta adresi ve tercih bayrağı tutulur; şifre kesinlikle saklanmaz.\n'
        '• Misafir (anonim) oturumlar Firebase Authentication tarafından üretilen geçici UID altında tutulur.',
  ),
  _LegalSection(
    '3. Üçüncü Taraf Hizmetler',
    'Uygulama kimlik doğrulama ve veri depolama için Google Firebase hizmetlerini kullanmaktadır. İlgili hizmet sağlayıcının kendi gizlilik şartları geçerlidir.',
  ),
  _LegalSection(
    '4. Veri Güncelleme, Saklama Süresi ve Silme',
    'Kullanıcılar ad, soyad ve isteğe bağlı profil bilgilerini Profil > Profili Düzenle ekranından diledikleri zaman güncelleyebilir. Kesin veri saklama süreleri ve resmi silme/imha prosedürleri yayın öncesinde [Üniversite / Kurum Adı] tarafından belirlenecektir.',
  ),
  _LegalSection(
    '5. Değişiklikler',
    'Bu taslak metin proje geliştirme sürecinde güncellenebilir. Resmi yayın öncesi hukuki onay alınması gerekir.',
  ),
];
