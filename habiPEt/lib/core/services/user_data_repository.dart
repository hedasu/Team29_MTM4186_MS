import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../features/auth/models/user_model.dart';
import '../../features/badges/models/badge_model.dart';
import '../../features/badges/repository/badge_repository.dart';
import '../../features/cupboard/models/cupboard_item_model.dart';
import '../../features/habits/models/habit_icon_helper.dart';
import '../../features/habits/models/habit_model.dart';
import '../../features/market/models/food_model.dart';
import '../../features/market/repository/market_repository.dart';
import '../../features/pets/controller/pet_controller.dart';
import '../../features/pets/models/pet_model.dart';

class DataException implements Exception {
  final String message;
  final String? code;

  const DataException(this.message, {this.code});

  @override
  String toString() => message;
}

class UserSessionSnapshot {
  final UserModel profile;
  final int coins;
  final PetModel pet;
  final List<HabitModel> habits;
  final List<BadgeModel> badges;
  final List<CupboardItemModel> cupboardItems;
  final bool soundEnabled;
  final bool dailyReminders;
  final int reminderHour;
  final int reminderMinute;
  final bool petReminders;
  final int petReminderHour;
  final int petReminderMinute;
  final String? selectedHabitId;
  final bool isNewUser;

  const UserSessionSnapshot({
    required this.profile,
    required this.coins,
    required this.pet,
    required this.habits,
    required this.badges,
    required this.cupboardItems,
    this.soundEnabled = true,
    this.dailyReminders = true,
    this.reminderHour = 20,
    this.reminderMinute = 0,
    this.petReminders = true,
    this.petReminderHour = 19,
    this.petReminderMinute = 0,
    this.selectedHabitId,
    this.isNewUser = false,
  });
}

class PurchaseResult {
  final int newCoins;
  final CupboardItemModel updatedItem;

  const PurchaseResult({required this.newCoins, required this.updatedItem});
}

class FeedResult {
  final PetModel updatedPet;
  final FoodModel consumedFood;
  final CupboardItemModel? remainingItem;
  final PetLevelUpResult levelUpResult;

  const FeedResult({
    required this.updatedPet,
    required this.consumedFood,
    required this.remainingItem,
    required this.levelUpResult,
  });
}

abstract class UserDataRepository {
  Future<UserSessionSnapshot> loadOrCreateUserSession({
    required UserModel authUser,
    RegistrationProfileData? registrationData,
  });

  Future<void> saveProfile(String uid, UserModel profile);

  Future<void> savePet(String uid, PetModel pet);

  Future<void> saveHabit(String uid, HabitModel habit);

  Future<void> saveBadgesAndCoins(
    String uid, {
    required List<BadgeModel> badges,
    required int coins,
    String? selectedHabitId,
  });

  Future<void> saveSelectedHabitFilter(String uid, String? selectedHabitId);

  Future<void> saveSettings(
    String uid, {
    required bool soundEnabled,
    required bool dailyReminders,
    required int reminderHour,
    required int reminderMinute,
    bool petReminders = true,
    int petReminderHour = 19,
    int petReminderMinute = 0,
  });

  Future<void> deleteAllUserData(String uid);

  Future<PurchaseResult> purchaseFoodAtomic({
    required String uid,
    required FoodModel food,
  });

  Future<FeedResult> feedPetAtomic({
    required String uid,
    required String foodId,
  });
}

class FirestoreUserDataRepository implements UserDataRepository {
  final FirebaseFirestore? _injectedFirestore;
  final MarketRepository _marketRepository;
  final BadgeRepository _badgeRepository;

  FirestoreUserDataRepository({
    FirebaseFirestore? firestore,
    MarketRepository? marketRepository,
    BadgeRepository? badgeRepository,
  }) : _injectedFirestore = firestore,
       _marketRepository = marketRepository ?? MarketRepository(),
       _badgeRepository = badgeRepository ?? BadgeRepository();

  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _firestore.collection('users').doc(uid);

  CollectionReference<Map<String, dynamic>> _habitsCol(String uid) =>
      _userDoc(uid).collection('habits');

  CollectionReference<Map<String, dynamic>> _badgesCol(String uid) =>
      _userDoc(uid).collection('badges');

  CollectionReference<Map<String, dynamic>> _cupboardCol(String uid) =>
      _userDoc(uid).collection('cupboard');

  CollectionReference<Map<String, dynamic>> _purchasesCol(String uid) =>
      _userDoc(uid).collection('purchases');

  @override
  Future<UserSessionSnapshot> loadOrCreateUserSession({
    required UserModel authUser,
    RegistrationProfileData? registrationData,
  }) async {
    try {
      final userRef = _userDoc(authUser.id);
      bool isNewUser = false;
      late Map<String, dynamic> userData;

      await _firestore.runTransaction((tx) async {
        final snapshot = await tx.get(userRef);
        if (!snapshot.exists || snapshot.data() == null) {
          isNewUser = true;
          final now = DateTime.now();
          final initialFirstName =
              registrationData?.firstName.trim() ??
              (authUser.firstName.trim().isNotEmpty
                  ? authUser.firstName.trim()
                  : authUser.name.trim());
          final initialLastName =
              registrationData?.lastName.trim() ?? authUser.lastName.trim();
          final resolvedFullName = '$initialFirstName $initialLastName'.trim();
          final displayName = resolvedFullName.isNotEmpty
              ? resolvedFullName
              : (authUser.isGuest ? 'Misafir Kullanıcı' : 'Kullanıcı');

          final initialPet = PetModel(
            id: 'active_pet',
            name: 'Mırnav',
            type: PetType.cat,
            level: 1,
            currentExp: 0,
            maxExp: 100,
            satiety: 75,
            appStartDate: now,
          );

          userData = {
            'uid': authUser.id,
            'firstName': initialFirstName,
            'lastName': initialLastName,
            'fullName': displayName,
            'email': authUser.email,
            'gender': registrationData?.gender?.name ?? authUser.gender?.name,
            'birthDate':
                (registrationData?.birthDate ?? authUser.birthDate) != null
                ? Timestamp.fromDate(
                    registrationData?.birthDate ?? authUser.birthDate!,
                  )
                : null,
            'isGuest': authUser.isGuest,
            'joinedDate': Timestamp.fromDate(now),
            'updatedAt': Timestamp.fromDate(now),
            'kvkkAcceptedAt': registrationData?.kvkkAcceptedAt != null
                ? Timestamp.fromDate(registrationData!.kvkkAcceptedAt!)
                : null,
            'coins': 0,
            'pet': _petToMap(initialPet),
            'settings': {
              'soundEnabled': true,
              'dailyReminders': true,
              'reminderHour': 20,
              'reminderMinute': 0,
              'petReminders': true,
              'petReminderHour': 19,
              'petReminderMinute': 0,
            },
            'selectedHabitId': null,
            'schemaVersion': 1,
          };

          tx.set(userRef, userData);
        } else {
          userData = Map<String, dynamic>.from(snapshot.data()!);
        }
      });

      final profile = _userFromMap(authUser, userData);
      final coins = _readInt(
        userData['coins'],
        fallback: 0,
      ).clamp(0, 999999999);
      final pet = _petFromMap(
        userData['pet'] is Map<String, dynamic>
            ? userData['pet'] as Map<String, dynamic>
            : (userData['pet'] is Map
                  ? Map<String, dynamic>.from(userData['pet'] as Map)
                  : null),
        fallbackStartDate: profile.joinedDate,
      );

      final settingsMap = userData['settings'] is Map
          ? Map<String, dynamic>.from(userData['settings'] as Map)
          : const <String, dynamic>{};

      final selectedHabitId = userData['selectedHabitId'] as String?;

      if (isNewUser) {
        final freshBadges = _badgeRepository.getFreshBadges();
        return UserSessionSnapshot(
          profile: profile,
          coins: 0,
          pet: pet,
          habits: const [],
          badges: freshBadges,
          cupboardItems: const [],
          soundEnabled: true,
          dailyReminders: true,
          reminderHour: 20,
          reminderMinute: 0,
          petReminders: true,
          petReminderHour: 19,
          petReminderMinute: 0,
          selectedHabitId: null,
          isNewUser: true,
        );
      }

      final results = await Future.wait([
        _habitsCol(authUser.id).get(),
        _badgesCol(authUser.id).get(),
        _cupboardCol(authUser.id).get(),
      ]);

      final habits = results[0].docs
          .map((doc) => _habitFromMap(doc.id, doc.data()))
          .toList();

      final savedBadgeMap = <String, Map<String, dynamic>>{
        for (final doc in results[1].docs) doc.id: doc.data(),
      };
      final badges = _mergeBadges(savedBadgeMap);

      final cupboardItems = results[2].docs
          .map((doc) => _cupboardItemFromMap(doc.id, doc.data()))
          .where((item) => item.quantity > 0)
          .toList();

      return UserSessionSnapshot(
        profile: profile,
        coins: coins,
        pet: pet,
        habits: habits,
        badges: badges,
        cupboardItems: cupboardItems,
        soundEnabled: settingsMap['soundEnabled'] as bool? ?? true,
        dailyReminders: settingsMap['dailyReminders'] as bool? ?? true,
        reminderHour: _readInt(
          settingsMap['reminderHour'],
          fallback: 20,
        ).clamp(0, 23),
        reminderMinute: _readInt(
          settingsMap['reminderMinute'],
          fallback: 0,
        ).clamp(0, 59),
        petReminders: settingsMap['petReminders'] as bool? ?? true,
        petReminderHour: _readInt(
          settingsMap['petReminderHour'],
          fallback: 19,
        ).clamp(0, 23),
        petReminderMinute: _readInt(
          settingsMap['petReminderMinute'],
          fallback: 0,
        ).clamp(0, 59),
        selectedHabitId: selectedHabitId,
        isNewUser: false,
      );
    } on FirebaseException catch (e, st) {
      debugPrint(
        '[FirestoreUserDataRepository] FirebaseException(${e.code}): ${e.message}\n$st',
      );
      throw DataException(_mapFirestoreError(e), code: e.code);
    } catch (e, st) {
      debugPrint('[FirestoreUserDataRepository] unexpected: $e\n$st');
      if (e.toString().contains('permission-denied')) {
        throw const DataException(
          'Firestore erişim izni reddedildi (permission-denied). Firebase Console > Firestore Database > Rules bölümünde firestore.rules kurallarını yayınlayın.',
          code: 'permission-denied',
        );
      }
      throw DataException(
        kDebugMode ? 'Kullanıcı verileri yüklenirken hata oluştu: $e' : 'Kullanıcı verileri yüklenirken bir hata oluştu. Lütfen tekrar deneyin.',
      );
    }
  }

  @override
  Future<void> saveProfile(String uid, UserModel profile) async {
    try {
      await _userDoc(uid).set({
        'uid': uid,
        'firstName': profile.firstName.trim(),
        'lastName': profile.lastName.trim(),
        'fullName': profile.displayName,
        'email': profile.email,
        'isGuest': profile.isGuest,
        'gender': profile.gender?.name,
        'birthDate': profile.birthDate != null
            ? Timestamp.fromDate(profile.birthDate!)
            : null,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw DataException(_mapFirestoreError(e), code: e.code);
    }
  }

  @override
  Future<void> savePet(String uid, PetModel pet) async {
    try {
      await _userDoc(uid).set({
        'pet': _petToMap(pet),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw DataException(_mapFirestoreError(e), code: e.code);
    }
  }

  @override
  Future<void> saveHabit(String uid, HabitModel habit) async {
    try {
      await _habitsCol(uid).doc(habit.id).set(_habitToMap(habit));
    } on FirebaseException catch (e) {
      throw DataException(_mapFirestoreError(e), code: e.code);
    }
  }

  @override
  Future<void> saveBadgesAndCoins(
    String uid, {
    required List<BadgeModel> badges,
    required int coins,
    String? selectedHabitId,
  }) async {
    try {
      final batch = _firestore.batch();
      batch.set(_userDoc(uid), {
        'coins': coins < 0 ? 0 : coins,
        'selectedHabitId': selectedHabitId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      for (final badge in badges) {
        if (badge.currentDays > 0 ||
            badge.isUnlocked ||
            badge.unlockedDate != null) {
          batch.set(_badgesCol(uid).doc(badge.id), {
            'id': badge.id,
            'currentDays': badge.currentDays,
            'isUnlocked': badge.isUnlocked,
            'unlockedDate': badge.unlockedDate != null
                ? Timestamp.fromDate(badge.unlockedDate!)
                : null,
            'habitId': badge.habitId,
            'habitTitle': badge.habitTitle,
          }, SetOptions(merge: true));
        }
      }

      await batch.commit();
    } on FirebaseException catch (e) {
      throw DataException(_mapFirestoreError(e), code: e.code);
    }
  }

  @override
  Future<void> saveSelectedHabitFilter(
    String uid,
    String? selectedHabitId,
  ) async {
    try {
      await _userDoc(uid).set({
        'selectedHabitId': selectedHabitId,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw DataException(_mapFirestoreError(e), code: e.code);
    }
  }

  @override
  Future<void> saveSettings(
    String uid, {
    required bool soundEnabled,
    required bool dailyReminders,
    required int reminderHour,
    required int reminderMinute,
    bool petReminders = true,
    int petReminderHour = 19,
    int petReminderMinute = 0,
  }) async {
    try {
      await _userDoc(uid).set({
        'settings': {
          'soundEnabled': soundEnabled,
          'dailyReminders': dailyReminders,
          'reminderHour': reminderHour,
          'reminderMinute': reminderMinute,
          'petReminders': petReminders,
          'petReminderHour': petReminderHour,
          'petReminderMinute': petReminderMinute,
        },
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw DataException(_mapFirestoreError(e), code: e.code);
    }
  }

  @override
  Future<void> deleteAllUserData(String uid) async {
    try {
      final collections = [
        _habitsCol(uid),
        _badgesCol(uid),
        _cupboardCol(uid),
        _purchasesCol(uid),
      ];

      for (final col in collections) {
        final snap = await col.get();
        if (snap.docs.isEmpty) continue;
        final batch = _firestore.batch();
        for (final doc in snap.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }

      await _userDoc(uid).delete();
    } on FirebaseException catch (e) {
      throw DataException(_mapFirestoreError(e), code: e.code);
    }
  }

  @override
  Future<PurchaseResult> purchaseFoodAtomic({
    required String uid,
    required FoodModel food,
  }) async {
    final catalogFood = _marketRepository.getAvailableFoods().firstWhere(
      (f) => f.id == food.id,
      orElse: () =>
          throw const DataException('Seçilen ürün markette bulunamadı.'),
    );

    try {
      return await _firestore.runTransaction((tx) async {
        final userRef = _userDoc(uid);
        final cupboardRef = _cupboardCol(uid).doc(catalogFood.id);
        final purchaseRef = _purchasesCol(uid).doc();

        final userSnap = await tx.get(userRef);
        if (!userSnap.exists || userSnap.data() == null) {
          throw const DataException('Kullanıcı verisi bulunamadı.');
        }
        final cupboardSnap = await tx.get(cupboardRef);

        final currentCoins = _readInt(userSnap.data()!['coins'], fallback: 0);
        if (currentCoins < catalogFood.priceInBadges) {
          throw const DataException(
            'Yeterli jetonun yok!',
            code: 'insufficient-funds',
          );
        }

        final existingQty = cupboardSnap.exists && cupboardSnap.data() != null
            ? _readInt(cupboardSnap.data()!['quantity'], fallback: 0)
            : 0;

        final newCoins = currentCoins - catalogFood.priceInBadges;
        final newQty = existingQty + 1;

        tx.update(userRef, {
          'coins': newCoins,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(cupboardRef, {
          'foodId': catalogFood.id,
          'name': catalogFood.name,
          'emoji': catalogFood.emoji,
          'description': catalogFood.description,
          'priceInBadges': catalogFood.priceInBadges,
          'satietyBoost': catalogFood.satietyBoost,
          'expBoost': catalogFood.expBoost,
          'quantity': newQty,
          'updatedAt': FieldValue.serverTimestamp(),
        });

        tx.set(purchaseRef, {
          'foodId': catalogFood.id,
          'foodName': catalogFood.name,
          'priceInBadges': catalogFood.priceInBadges,
          'quantity': 1,
          'createdAt': FieldValue.serverTimestamp(),
        });

        return PurchaseResult(
          newCoins: newCoins,
          updatedItem: CupboardItemModel(food: catalogFood, quantity: newQty),
        );
      });
    } on DataException {
      rethrow;
    } on FirebaseException catch (e) {
      throw DataException(_mapFirestoreError(e), code: e.code);
    }
  }

  @override
  Future<FeedResult> feedPetAtomic({
    required String uid,
    required String foodId,
  }) async {
    try {
      return await _firestore.runTransaction((tx) async {
        final userRef = _userDoc(uid);
        final cupboardRef = _cupboardCol(uid).doc(foodId);

        final userSnap = await tx.get(userRef);
        if (!userSnap.exists || userSnap.data() == null) {
          throw const DataException('Kullanıcı verisi bulunamadı.');
        }

        final cupboardSnap = await tx.get(cupboardRef);
        if (!cupboardSnap.exists || cupboardSnap.data() == null) {
          throw const DataException('Bu yiyecek dolabında kalmadı.');
        }

        final item = _cupboardItemFromMap(foodId, cupboardSnap.data()!);
        if (item.quantity <= 0) {
          throw const DataException('Bu yiyecek dolabında kalmadı.');
        }

        final userData = userSnap.data()!;
        final joinedDate = _readDate(userData['joinedDate']) ?? DateTime.now();
        final currentPet = _petFromMap(
          userData['pet'] is Map
              ? Map<String, dynamic>.from(userData['pet'] as Map)
              : null,
          fallbackStartDate: joinedDate,
        );

        final applied = applyFeedToPet(
          currentPet,
          satietyBoost: item.food.satietyBoost,
          expBoost: item.food.expBoost,
        );

        final nextQty = item.quantity - 1;
        CupboardItemModel? remainingItem;
        if (nextQty <= 0) {
          tx.delete(cupboardRef);
        } else {
          remainingItem = item.copyWith(quantity: nextQty);
          tx.update(cupboardRef, {
            'quantity': nextQty,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }

        tx.update(userRef, {
          'pet': _petToMap(applied.pet),
          'updatedAt': FieldValue.serverTimestamp(),
        });

        return FeedResult(
          updatedPet: applied.pet,
          consumedFood: item.food,
          remainingItem: remainingItem,
          levelUpResult: applied.result,
        );
      });
    } on DataException {
      rethrow;
    } on FirebaseException catch (e) {
      throw DataException(_mapFirestoreError(e), code: e.code);
    }
  }

  static ({PetModel pet, PetLevelUpResult result}) applyFeedToPet(
    PetModel current, {
    required int satietyBoost,
    required int expBoost,
  }) {
    final oldStage = current.growthStage;
    final newSatiety = (current.satiety + satietyBoost).clamp(0, 100);
    int newExp = current.currentExp + expBoost;
    int newLevel = current.level;
    int newMaxExp = current.maxExp;
    bool leveledUp = false;

    while (newExp >= newMaxExp) {
      newExp -= newMaxExp;
      newLevel += 1;
      newMaxExp = (newMaxExp * 1.25).round();
      leveledUp = true;
    }

    final updated = current.copyWith(
      satiety: newSatiety,
      currentExp: newExp,
      level: newLevel,
      maxExp: newMaxExp,
    );

    final stageEvolved = leveledUp && (updated.growthStage != oldStage);
    return (
      pet: updated,
      result: PetLevelUpResult(
        leveledUp: leveledUp,
        stageEvolved: stageEvolved,
        newStage: updated.growthStage,
        newLevel: newLevel,
      ),
    );
  }

  UserModel _userFromMap(UserModel authUser, Map<String, dynamic> data) {
    final firstName = (data['firstName'] as String? ?? '').trim();
    final lastName = (data['lastName'] as String? ?? '').trim();
    final fullName = (data['fullName'] as String? ?? '').trim();
    final email = (data['email'] as String? ?? authUser.email).trim();
    final resolvedName = fullName.isNotEmpty
        ? fullName
        : ('$firstName $lastName'.trim().isNotEmpty
              ? '$firstName $lastName'.trim()
              : authUser.displayName);

    return UserModel(
      id: authUser.id,
      name: resolvedName,
      firstName: firstName,
      lastName: lastName,
      email: authUser.isGuest ? 'Misafir oturumu' : email,
      gender: UserGender.fromName(data['gender'] as String?),
      birthDate: _readDate(data['birthDate']),
      joinedDate: _readDate(data['joinedDate']) ?? authUser.joinedDate,
      isGuest: data['isGuest'] as bool? ?? authUser.isGuest,
      isEmailVerified: authUser.isEmailVerified,
      kvkkAcceptedAt: _readDate(data['kvkkAcceptedAt']),
    );
  }

  Map<String, dynamic> _petToMap(PetModel pet) {
    return {
      'id': pet.id,
      'name': pet.name,
      'type': pet.type.name,
      'level': pet.level,
      'currentExp': pet.currentExp,
      'maxExp': pet.maxExp,
      'satiety': pet.satiety,
      'appStartDate': Timestamp.fromDate(pet.appStartDate),
    };
  }

  PetModel _petFromMap(
    Map<String, dynamic>? data, {
    required DateTime fallbackStartDate,
  }) {
    if (data == null) {
      return PetModel(
        id: 'active_pet',
        name: 'Mırnav',
        type: PetType.cat,
        level: 1,
        currentExp: 0,
        maxExp: 100,
        satiety: 75,
        appStartDate: fallbackStartDate,
      );
    }

    final typeName = data['type'] as String? ?? PetType.cat.name;
    final petType = PetType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => PetType.cat,
    );

    return PetModel(
      id: data['id'] as String? ?? 'active_pet',
      name: (data['name'] as String? ?? petType.defaultName).trim().isNotEmpty
          ? (data['name'] as String).trim()
          : petType.defaultName,
      type: petType,
      level: _readInt(data['level'], fallback: 1).clamp(1, 999),
      currentExp: _readInt(data['currentExp'], fallback: 0).clamp(0, 999999),
      maxExp: _readInt(data['maxExp'], fallback: 100).clamp(1, 999999),
      satiety: _readInt(data['satiety'], fallback: 75).clamp(0, 100),
      appStartDate: _readDate(data['appStartDate']) ?? fallbackStartDate,
    );
  }

  Map<String, dynamic> _habitToMap(HabitModel habit) {
    final normalizedDates =
        habit.completedDates.map(_formatDateKey).toSet().toList()..sort();

    return {
      'id': habit.id,
      'title': habit.title,
      'target': habit.target,
      'category': habit.category,
      'iconKey': HabitIconHelper.keyForIcon(habit.icon),
      'iconCodePoint': habit.icon.codePoint,
      'colorValue': habit.color.toARGB32(),
      'startDate': Timestamp.fromDate(habit.startDate),
      'currentStreak': habit.currentStreak,
      'bestStreak': habit.bestStreak,
      'completedDates': normalizedDates,
      'isArchived': habit.isArchived,
      'reminderHour': habit.reminderHour,
      'reminderMinute': habit.reminderMinute,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  HabitModel _habitFromMap(String docId, Map<String, dynamic> data) {
    final rawDates = data['completedDates'];
    final completedDates = <DateTime>[];
    if (rawDates is List) {
      for (final entry in rawDates) {
        if (entry is String) {
          final parsed = _parseDateKey(entry);
          if (parsed != null) completedDates.add(parsed);
        } else if (entry is Timestamp) {
          final dt = entry.toDate();
          completedDates.add(DateTime(dt.year, dt.month, dt.day));
        }
      }
    }

    return HabitModel(
      id: data['id'] as String? ?? docId,
      title: data['title'] as String? ?? 'Alışkanlık',
      target: data['target'] as String? ?? 'Her gün düzenli tekrar',
      category: data['category'] as String? ?? 'Sağlık',
      icon: HabitIconHelper.iconForKey(
        data['iconKey'] as String?,
        codePoint: data['iconCodePoint'] is num
            ? (data['iconCodePoint'] as num).toInt()
            : null,
      ),
      color: Color(_readInt(data['colorValue'], fallback: 0xFF6EA286)),
      startDate: _readDate(data['startDate']) ?? DateTime.now(),
      currentStreak: _readInt(
        data['currentStreak'],
        fallback: 0,
      ).clamp(0, 99999),
      bestStreak: _readInt(data['bestStreak'], fallback: 0).clamp(0, 99999),
      completedDates: completedDates,
      isArchived: data['isArchived'] as bool? ?? false,
      reminderHour: data['reminderHour'] is num
          ? (data['reminderHour'] as num).toInt().clamp(0, 23)
          : null,
      reminderMinute: data['reminderMinute'] is num
          ? (data['reminderMinute'] as num).toInt().clamp(0, 59)
          : null,
    );
  }

  List<BadgeModel> _mergeBadges(Map<String, Map<String, dynamic>> saved) {
    final baseBadges = _badgeRepository.getFreshBadges();
    return baseBadges.map((badge) {
      final raw = saved[badge.id];
      if (raw == null) return badge;
      return badge.copyWith(
        currentDays: _readInt(
          raw['currentDays'],
          fallback: 0,
        ).clamp(0, badge.targetDays),
        isUnlocked: raw['isUnlocked'] as bool? ?? false,
        unlockedDate: _readDate(raw['unlockedDate']),
        habitId: raw['habitId'] as String?,
        habitTitle: raw['habitTitle'] as String?,
      );
    }).toList();
  }

  CupboardItemModel _cupboardItemFromMap(
    String docId,
    Map<String, dynamic> data,
  ) {
    final food = FoodModel(
      id: data['foodId'] as String? ?? docId,
      name: data['name'] as String? ?? 'Yiyecek',
      emoji: data['emoji'] as String? ?? '🍎',
      description: data['description'] as String? ?? '',
      priceInBadges: _readInt(data['priceInBadges'], fallback: 0),
      satietyBoost: _readInt(data['satietyBoost'], fallback: 10),
      expBoost: _readInt(data['expBoost'], fallback: 10),
    );
    return CupboardItemModel(
      food: food,
      quantity: _readInt(data['quantity'], fallback: 0).clamp(0, 99999),
    );
  }

  static String _formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? _parseDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  static DateTime? _readDate(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  static int _readInt(dynamic value, {required int fallback}) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return fallback;
  }

  static String _mapFirestoreError(FirebaseException e) {
    switch (e.code) {
      case 'permission-denied':
        return 'Firestore erişim izni reddedildi (permission-denied). Firebase Console > Firestore Database > Rules bölümünde firestore.rules kurallarını yayınlayın.';
      case 'unavailable':
        return 'Firestore sunucusuna ulaşılamadı (unavailable). İnternet bağlantınızı kontrol edin.';
      case 'failed-precondition':
        return 'Firestore veritabanı henüz hazır değil (failed-precondition).';
      case 'unauthenticated':
        return 'Oturum doğrulaması tamamlanamadı (unauthenticated). Lütfen tekrar giriş yapın.';
      case 'deadline-exceeded':
        return 'Firestore bağlantısı zaman aşımına uğradı (deadline-exceeded). Lütfen tekrar deneyin.';
      case 'aborted':
        return 'İşlem çakışma nedeniyle tamamlanamadı. Lütfen tekrar deneyin.';
      case 'not-found':
        return 'İstenen kayıt veya Firestore veritabanı bulunamadı (not-found).';
      case 'invalid-argument':
        return 'Geçersiz veri gönderildi (invalid-argument).';
      case 'resource-exhausted':
        return 'Firestore kota sınırına ulaşıldı (resource-exhausted).';
      case 'cancelled':
        return 'İşlem iptal edildi. Lütfen tekrar deneyin.';
      default:
        return 'Veriler işlenirken bir hata oluştu (${e.code}). Lütfen tekrar deneyin.';
    }
  }
}
