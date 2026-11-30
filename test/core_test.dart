import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:vardiya_app/core/network/json.dart';
import 'package:vardiya_app/core/network/paginated.dart';
import 'package:vardiya_app/core/session/edit_permissions.dart';
import 'package:vardiya_app/core/session/session_models.dart';
import 'package:vardiya_app/core/utils/formatters.dart';
import 'package:vardiya_app/core/utils/validators.dart';

void main() {
  setUpAll(() => initializeDateFormatting('tr_TR'));

  group('V (doğrulayıcılar)', () {
    test('T.C. Kimlik algoritması', () {
      expect(V.isValidTc('10000000146'), isTrue);
      expect(V.isValidTc('12345678901'), isFalse);
      expect(V.isValidTc('01234567890'), isFalse);
      expect(V.tcKimlik(''), isNotNull);
      expect(V.tcKimlik('', required: false), isNull);
    });

    test('IBAN mod-97', () {
      expect(V.iban('TR33 0006 1005 1978 6457 8413 26'), isNull);
      expect(V.iban('TR33 0006 1005 1978 6457 8413 27'), isNotNull);
      expect(V.iban(''), isNull);
      expect(V.iban('DE89370400440532013000'), isNotNull);
    });

    test('Cep telefonu', () {
      expect(V.trMobile('532 123 45 67'), isNull);
      expect(V.trMobile('0532 123 45 67'), isNull);
      expect(V.trMobile('+90 532 123 45 67'), isNull);
      expect(V.trMobile('212 123 45 67'), isNotNull);
      expect(V.trMobile('53212'), isNotNull);
    });

    test('E-posta (uzun TLD kabul)', () {
      expect(V.email('ali@firma.com.tr'), isNull);
      expect(V.email('ali@firma.istanbul'), isNull);
      expect(V.email('ali@'), isNotNull);
      expect(V.email('   '), isNotNull);
    });

    test('Zorunlu alan boşlukları boş sayar', () {
      expect(V.required('Ad')('   '), isNotNull);
      expect(V.required('Ad')('Ali'), isNull);
    });
  });

  group('json yardımcıları', () {
    test('toleranslı sayı/bool okuma', () {
      expect(asInt('12'), 12);
      expect(asInt('12.7'), 12);
      expect(asInt(null, 5), 5);
      expect(asDouble('3,5'), 3.5);
      expect(asBool('1'), isTrue);
      expect(asBool('true'), isTrue);
      expect(asBool(0), isFalse);
      expect(asIntOrNull(''), isNull);
    });

    test('tarih okuma ve uydurmama', () {
      expect(asDate('2026-11-30 14:05:00'), DateTime(2026, 11, 30, 14, 5));
      expect(asDate('30.11.2026'), DateTime(2026, 11, 30));
      expect(asDate('geçersiz'), isNull);
      expect(asDate(null), isNull);
    });

    test('data sarmalı açma', () {
      expect(unwrapMap({'data': {'a': 1}})['a'], 1);
      expect(unwrapMap({'a': 2})['a'], 2);
      expect(unwrapList({'data': [1, 2]}), [1, 2]);
      expect(unwrapList({'data': {'requests': [3]}}, keys: ['requests']), [3]);
    });
  });

  group('Paginated', () {
    test('pagination alt nesnesi', () {
      final p = Paginated.fromResponse<int>(
        {
          'data': [
            {'id': 1},
            {'id': 2},
          ],
          'pagination': {'current_page': 1, 'last_page': 3, 'total': 25},
        },
        (j) => asInt(j['id']),
      );
      expect(p.items, [1, 2]);
      expect(p.hasMore, isTrue);
      expect(p.total, 25);
    });

    test('kökte sayfalama (Laravel)', () {
      final p = Paginated.fromResponse<int>(
        {
          'data': [
            {'id': 1},
          ],
          'current_page': 2,
          'last_page': 2,
          'total': 11,
        },
        (j) => asInt(j['id']),
      );
      expect(p.hasMore, isFalse);
      expect(p.currentPage, 2);
    });

    test('data içinde Laravel paginator', () {
      final p = Paginated.fromResponse<int>(
        {
          'data': {
            'current_page': 1,
            'last_page': 4,
            'total': 40,
            'data': [
              {'id': 7},
            ],
          },
        },
        (j) => asInt(j['id']),
      );
      expect(p.items, [7]);
      expect(p.hasMore, isTrue);
      expect(p.total, 40);
    });
  });

  group('Oturum modelleri', () {
    test('onay durumu ve varsayılan izinler', () {
      final a = ApprovalStatus.fromResponse({
        'data': {'mobile_approved': 1, 'is_approved': true, 'permissions': {'can_view_shifts': 1}},
      });
      expect(a.isApproved, isTrue);
      expect(a.permissions.canViewShifts, isTrue);
      expect(a.permissions.canViewJobs, isTrue); // yoksa true
      expect(a.permissions.canViewPayments, isFalse); // yoksa false

      final r = ApprovalStatus.fromResponse({'mobile_approved': 2});
      expect(r.isRejected, isTrue);
      expect(r.isApproved, isFalse);
    });

    test('düzenleme izinleri ve belge eşlemesi', () {
      final p = EditPermissions.fromResponse({
        'permissions': {
          'profile': {'can_edit_phone': true, 'can_view_bank_info': false},
          'documents': {
            'sgk': {'can_view': true, 'can_upload': true},
          },
          'view': {'can_view_worked_hours': '1'},
        },
      });
      expect(p.canEdit('can_edit_phone'), isTrue);
      expect(p.canEdit('can_edit_email'), isFalse);
      expect(p.canView('can_view_bank_info'), isFalse);
      expect(p.canView('can_view_contact_info'), isTrue);
      expect(p.document('sgk_file').canUpload, isTrue);
      expect(p.document('kvkk').canView, isFalse);
      expect(p.stat('can_view_worked_hours'), isTrue);
    });
  });

  group('Biçimlendirme', () {
    test('para ve saat', () {
      expect(Fmt.money(1500), contains('1.500'));
      expect(Fmt.money(1500.5), contains('1.500,50'));
      expect(Fmt.hours(7.5), '7,5 sa');
      expect(Fmt.hours(8), '8 sa');
    });

    test('tarih ve telefon', () {
      expect(Fmt.date(DateTime(2026, 3, 5)), '05.03.2026');
      expect(Fmt.apiDate(DateTime(2026, 3, 5)), '2026-03-05');
      expect(Fmt.phone('5321234567'), '0 (532) 123 45 67');
    });

    test('göreli zaman', () {
      final now = DateTime(2026, 11, 30, 12);
      expect(Fmt.relative(now.subtract(const Duration(minutes: 5)), now: now), '5 dk önce');
      expect(Fmt.relative(now.subtract(const Duration(days: 1)), now: now), 'dün');
    });

    test('telefon maskesi', () {
      final f = TrPhoneInputFormatter();
      final v = f.formatEditUpdate(TextEditingValue.empty, const TextEditingValue(text: '05321234567'));
      expect(v.text, '532 123 45 67');
      expect(TrPhoneInputFormatter.digits('+90 532 123 45 67'), '5321234567');
    });

    test('IBAN maskesi', () {
      final v = IbanInputFormatter().formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: 'tr330006100519786457841326'),
      );
      expect(v.text, 'TR33 0006 1005 1978 6457 8413 26');
    });
  });
}
