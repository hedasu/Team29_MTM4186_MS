import 'package:habipet/core/services/user_data_repository.dart';
import 'package:habipet/features/auth/models/user_model.dart';
import 'package:habipet/features/badges/models/badge_model.dart';
import 'package:habipet/features/badges/repository/badge_repository.dart';
import 'package:habipet/features/cupboard/models/cupboard_item_model.dart';
import 'package:habipet/features/habits/models/habit_model.dart';
import 'package:habipet/features/market/models/food_model.dart';
import 'package:habipet/features/market/repository/market_repository.dart';
import 'package:habipet/features/pets/models/pet_model.dart';

class InMemoryUserDataRepository implements UserDataRepository {
  final Map<String, UserSessionSnapshot> sessions = {};
  final MarketRepository _marketRepository = MarketRepository();
  final BadgeRepository _badgeRepository = BadgeRepository();
  final List<String> savedProfileUids = [];
  final List<String> purchasedFoodIds = [];
  final List<String> deletedUids = [];

  @override
  Future<UserSessionSnapshot> loadOrCreateUserSession({
    required UserModel authUser,
    RegistrationProfileData? registrationData,
  }) async {
    final existing = sessions[authUser.id];
    if (existing != null) {
      return existing;
    }

    final now = DateTime.now();
    final firstName = registrationData?.firstName.trim() ?? authUser.firstName;
    final lastName = registrationData?.lastName.trim() ?? authUser.lastName;
    final fullName = '$firstName $lastName'.trim();

    final created = UserSessionSnapshot(
      profile: authUser.copyWith(
        name: fullName.isNotEmpty ? fullName : authUser.name,
        firstName: firstName,
        lastName: lastName,
        gender: registrationData?.gender ?? authUser.gender,
        birthDate: registrationData?.birthDate ?? authUser.birthDate,
        joinedDate: now,
        kvkkAcceptedAt: registrationData?.kvkkAcceptedAt,
      ),
      coins: 0,
      pet: PetModel(
        id: 'active_pet',
        name: 'Mırnav',
        type: PetType.cat,
        level: 1,
        currentExp: 0,
        maxExp: 100,
        satiety: 75,
        appStartDate: now,
      ),
      habits: const [],
      badges: _badgeRepository.getFreshBadges(),
      cupboardItems: const [],
      isNewUser: true,
    );
    sessions[authUser.id] = created;
    return created;
  }

  void _update(String uid, UserSessionSnapshot Function(UserSessionSnapshot s) fn) {
    final current = sessions[uid];
    if (current != null) {
      sessions[uid] = fn(current);
    }
  }

  @override
  Future<void> saveProfile(String uid, UserModel profile) async {
    savedProfileUids.add(uid);
    _update(
      uid,
      (s) => UserSessionSnapshot(
        profile: profile,
        coins: s.coins,
        pet: s.pet,
        habits: s.habits,
        badges: s.badges,
        cupboardItems: s.cupboardItems,
        soundEnabled: s.soundEnabled,
        dailyReminders: s.dailyReminders,
        reminderHour: s.reminderHour,
        reminderMinute: s.reminderMinute,
        selectedHabitId: s.selectedHabitId,
      ),
    );
  }

  @override
  Future<void> savePet(String uid, PetModel pet) async {
    _update(
      uid,
      (s) => UserSessionSnapshot(
        profile: s.profile,
        coins: s.coins,
        pet: pet,
        habits: s.habits,
        badges: s.badges,
        cupboardItems: s.cupboardItems,
        soundEnabled: s.soundEnabled,
        dailyReminders: s.dailyReminders,
        reminderHour: s.reminderHour,
        reminderMinute: s.reminderMinute,
        selectedHabitId: s.selectedHabitId,
      ),
    );
  }

  @override
  Future<void> saveHabit(String uid, HabitModel habit) async {
    _update(uid, (s) {
      final list = List<HabitModel>.from(s.habits);
      final idx = list.indexWhere((h) => h.id == habit.id);
      if (idx >= 0) {
        list[idx] = habit;
      } else {
        list.add(habit);
      }
      return UserSessionSnapshot(
        profile: s.profile,
        coins: s.coins,
        pet: s.pet,
        habits: list,
        badges: s.badges,
        cupboardItems: s.cupboardItems,
        soundEnabled: s.soundEnabled,
        dailyReminders: s.dailyReminders,
        reminderHour: s.reminderHour,
        reminderMinute: s.reminderMinute,
        selectedHabitId: s.selectedHabitId,
      );
    });
  }

  @override
  Future<void> saveBadgesAndCoins(
    String uid, {
    required List<BadgeModel> badges,
    required int coins,
    String? selectedHabitId,
  }) async {
    _update(
      uid,
      (s) => UserSessionSnapshot(
        profile: s.profile,
        coins: coins,
        pet: s.pet,
        habits: s.habits,
        badges: badges,
        cupboardItems: s.cupboardItems,
        soundEnabled: s.soundEnabled,
        dailyReminders: s.dailyReminders,
        reminderHour: s.reminderHour,
        reminderMinute: s.reminderMinute,
        selectedHabitId: selectedHabitId,
      ),
    );
  }

  @override
  Future<void> saveSelectedHabitFilter(String uid, String? selectedHabitId) async {
    _update(
      uid,
      (s) => UserSessionSnapshot(
        profile: s.profile,
        coins: s.coins,
        pet: s.pet,
        habits: s.habits,
        badges: s.badges,
        cupboardItems: s.cupboardItems,
        soundEnabled: s.soundEnabled,
        dailyReminders: s.dailyReminders,
        reminderHour: s.reminderHour,
        reminderMinute: s.reminderMinute,
        selectedHabitId: selectedHabitId,
      ),
    );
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
    _update(
      uid,
      (s) => UserSessionSnapshot(
        profile: s.profile,
        coins: s.coins,
        pet: s.pet,
        habits: s.habits,
        badges: s.badges,
        cupboardItems: s.cupboardItems,
        soundEnabled: soundEnabled,
        dailyReminders: dailyReminders,
        reminderHour: reminderHour,
        reminderMinute: reminderMinute,
        petReminders: petReminders,
        petReminderHour: petReminderHour,
        petReminderMinute: petReminderMinute,
        selectedHabitId: s.selectedHabitId,
      ),
    );
  }

  @override
  Future<void> deleteAllUserData(String uid) async {
    deletedUids.add(uid);
    sessions.remove(uid);
  }

  @override
  Future<PurchaseResult> purchaseFoodAtomic({
    required String uid,
    required FoodModel food,
  }) async {
    final s = sessions[uid];
    if (s == null) throw const DataException('Kullanıcı verisi bulunamadı.');

    final catalogFood = _marketRepository.getAvailableFoods().firstWhere(
          (f) => f.id == food.id,
          orElse: () => throw const DataException('Seçilen ürün markette bulunamadı.'),
        );

    if (s.coins < catalogFood.priceInBadges) {
      throw const DataException('Yeterli jetonun yok!', code: 'insufficient-funds');
    }

    final items = List<CupboardItemModel>.from(s.cupboardItems);
    final idx = items.indexWhere((i) => i.food.id == catalogFood.id);
    final CupboardItemModel updatedItem;
    if (idx >= 0) {
      updatedItem = items[idx].copyWith(quantity: items[idx].quantity + 1);
      items[idx] = updatedItem;
    } else {
      updatedItem = CupboardItemModel(food: catalogFood, quantity: 1);
      items.add(updatedItem);
    }

    final newCoins = s.coins - catalogFood.priceInBadges;
    sessions[uid] = UserSessionSnapshot(
      profile: s.profile,
      coins: newCoins,
      pet: s.pet,
      habits: s.habits,
      badges: s.badges,
      cupboardItems: items,
      soundEnabled: s.soundEnabled,
      dailyReminders: s.dailyReminders,
      reminderHour: s.reminderHour,
      reminderMinute: s.reminderMinute,
      selectedHabitId: s.selectedHabitId,
    );
    purchasedFoodIds.add(catalogFood.id);
    return PurchaseResult(newCoins: newCoins, updatedItem: updatedItem);
  }

  @override
  Future<FeedResult> feedPetAtomic({
    required String uid,
    required String foodId,
  }) async {
    final s = sessions[uid];
    if (s == null) throw const DataException('Kullanıcı verisi bulunamadı.');

    final items = List<CupboardItemModel>.from(s.cupboardItems);
    final idx = items.indexWhere((i) => i.food.id == foodId);
    if (idx < 0 || items[idx].quantity <= 0) {
      throw const DataException('Bu yiyecek dolabında kalmadı.');
    }

    final existing = items[idx];
    final applied = FirestoreUserDataRepository.applyFeedToPet(
      s.pet,
      satietyBoost: existing.food.satietyBoost,
      expBoost: existing.food.expBoost,
    );

    CupboardItemModel? remaining;
    if (existing.quantity <= 1) {
      items.removeAt(idx);
    } else {
      remaining = existing.copyWith(quantity: existing.quantity - 1);
      items[idx] = remaining;
    }

    sessions[uid] = UserSessionSnapshot(
      profile: s.profile,
      coins: s.coins,
      pet: applied.pet,
      habits: s.habits,
      badges: s.badges,
      cupboardItems: items,
      soundEnabled: s.soundEnabled,
      dailyReminders: s.dailyReminders,
      reminderHour: s.reminderHour,
      reminderMinute: s.reminderMinute,
      selectedHabitId: s.selectedHabitId,
    );

    return FeedResult(
      updatedPet: applied.pet,
      consumedFood: existing.food,
      remainingItem: remaining,
      levelUpResult: applied.result,
    );
  }
}
