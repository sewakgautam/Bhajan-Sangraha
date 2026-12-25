import '../models/greeting.dart';

class GreetingService {
  GreetingService._();
  static final GreetingService instance = GreetingService._();

  /// The deity each weekday is commonly kept for, Monday first to match
  /// [DateTime.weekday]. Every category here has bhajans to open.
  static const List<Greeting> _byWeekday = [
    Greeting(nameDevanagari: 'जय शम्भो', nameEnglish: 'Jai Shambho', categoryId: 'shiv'),
    Greeting(nameDevanagari: 'जय गणेश', nameEnglish: 'Jai Ganesh', categoryId: 'ganesh'),
    Greeting(nameDevanagari: 'राधे राधे', nameEnglish: 'Radhe Radhe', categoryId: 'krishna'),
    Greeting(nameDevanagari: 'जय विष्णु', nameEnglish: 'Jai Vishnu', categoryId: 'bishnu'),
    Greeting(nameDevanagari: 'जय माता दी', nameEnglish: 'Jai Mata Di', categoryId: 'devi'),
    Greeting(nameDevanagari: 'जय बजरंगबली', nameEnglish: 'Jai Bajrangbali', categoryId: 'hanuman'),
    Greeting(nameDevanagari: 'जय सूर्यदेव', nameEnglish: 'Jai Suryadev', categoryId: 'surya'),
  ];

  /// The greeting for [day], by its weekday.
  Greeting greetingFor(DateTime day) => _byWeekday[day.weekday - 1];
}
