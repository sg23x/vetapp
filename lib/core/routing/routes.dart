/// Central route paths. Concrete builders keep call sites free of typos.
class Routes {
  // shell / auth
  static const splash = '/splash';
  static const login = '/login';
  static const otp = '/login/otp';
  static const vetLogin = '/vet-login';
  static const clinicRegister = '/clinic-register';
  static const consent = '/consent';

  // owner
  static const home = '/home';
  static const addPet = '/add-pet';
  static const reminders = '/reminders';
  static const settings = '/settings';
  static const appointments = '/appointments';
  static String petDashboard(String id) => '/pet/$id';
  static String petEdit(String id) => '/pet/$id/edit';
  static String health(String id) => '/pet/$id/health';
  static String petIdCard(String id) => '/pet/$id/id';
  static String uploadReport(String id) => '/pet/$id/upload-report';
  static String bookAppointment(String id) => '/pet/$id/book';
  static String ownerAddVaccination(String id) => '/pet/$id/add-vaccination';
  static String ownerAddDeworming(String id) => '/pet/$id/add-deworming';
  static String ownerAddMedication(String id) => '/pet/$id/add-medication';

  // vet panel
  static const vetHome = '/vet';
  static const vetAppointments = '/vet/appointments';
  static const vetSecondOpinions = '/vet/second-opinions';
  static String vetAppointment(String id) => '/vet/appointments/$id';
  static String vetSecondOpinion(String id) => '/vet/second-opinions/$id';
  static String vetPet(String id) => '/vet/pet/$id';
  static String vetAddVisit(String id) => '/vet/pet/$id/add-visit';
  static String vetAddVaccination(String id) => '/vet/pet/$id/add-vaccination';
  static String vetAddDeworming(String id) => '/vet/pet/$id/add-deworming';
  static String vetAddMedication(String id) => '/vet/pet/$id/add-medication';
  static String vetUploadReport(String id) => '/vet/pet/$id/upload-report';

  // public (no auth)
  static String publicCard(String shareId) => '/id/$shareId';
}
