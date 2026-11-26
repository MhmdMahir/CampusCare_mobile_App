// Seed data, based on the Figma design.
// SqliteService inserts it the first time the local database is created.

import '../shared/models/app_user.dart';
import '../shared/models/category.dart';
import '../shared/models/report.dart';
import '../shared/models/task.dart';
import '../shared/models/venue.dart';

final seedReports = [
  Report(
    id: 'R-0142',
    title: 'Broken ceiling fan',
    venue: 'Block D',
    room: 'D201',
    category: 'Electrical',
    reportedBy: 'Lim Wei Jie',
    submittedAt: DateTime(2026, 11, 12, 10, 24),
    description:
        'The ceiling fan at the back of the room wobbles and makes a grinding noise when switched on.',
  ),
  Report(
    id: 'R-0141',
    title: 'Wi-Fi keeps dropping',
    venue: 'Cafeteria',
    category: 'Network',
    reportedBy: 'Tan Mei Ling',
    submittedAt: DateTime(2026, 11, 11, 14, 30),
    description: 'Wi-Fi disconnects every few minutes near the back tables.',
  ),
  Report(
    id: 'R-0140',
    title: 'Aircon dripping water',
    venue: 'Block B',
    room: 'B210',
    category: 'Air-cond',
    reportedBy: 'Dr. Nurul Aina',
    submittedAt: DateTime(2026, 11, 11, 8, 15),
    description: 'Water drips from the aircon unit onto the front desks.',
  ),
  Report(
    id: 'R-0139',
    title: 'Leaking pipe in washroom',
    venue: 'Library',
    room: 'Level 2',
    category: 'Plumbing',
    reportedBy: 'Tan Mei Ling',
    submittedAt: DateTime(2026, 11, 10, 9, 5),
    status: ReportStatus.inProgress,
    description:
        'The pipe under the sink in the washroom is leaking onto the floor.',
  ),
  Report(
    id: 'R-0138',
    title: 'Noisy ceiling fan',
    venue: 'Block D',
    room: 'D105',
    category: 'Electrical',
    reportedBy: 'Dr. Nurul Aina',
    submittedAt: DateTime(2026, 11, 9, 16, 40),
    status: ReportStatus.inProgress,
    description: 'The fan motor hums loudly during lectures.',
  ),
  Report(
    id: 'R-0137',
    title: 'Projector not working',
    venue: 'Block K',
    room: 'K305',
    category: 'Electrical',
    reportedBy: 'Dr. Nurul Aina',
    submittedAt: DateTime(2026, 11, 9, 11, 0),
    status: ReportStatus.invalid,
    description: 'The projector does not turn on.',
    rejectReason: 'Duplicate report',
  ),
  Report(
    id: 'R-0135',
    title: 'Wobbly chair',
    venue: 'Block A',
    room: 'A102',
    category: 'Furniture',
    reportedBy: 'Lim Wei Jie',
    submittedAt: DateTime(2026, 11, 8, 13, 20),
    status: ReportStatus.resolved,
    description: 'One of the chairs in the second row has a loose leg.',
  ),
  Report(
    id: 'R-0134',
    title: 'Aircon not cold',
    venue: 'Block B',
    room: 'B105',
    category: 'Air-cond',
    reportedBy: 'Lim Wei Jie',
    submittedAt: DateTime(2026, 11, 7, 10, 10),
    status: ReportStatus.inProgress,
    description: 'The aircon is running but the room stays warm.',
  ),
  Report(
    id: 'R-0133',
    title: 'No internet in lab',
    venue: 'Block K',
    room: 'K201',
    category: 'Network',
    reportedBy: 'Tan Mei Ling',
    submittedAt: DateTime(2026, 11, 6, 15, 45),
    status: ReportStatus.inProgress,
    description: 'None of the lab PCs can connect to the internet.',
  ),
  Report(
    id: 'R-0132',
    title: 'Flickering light',
    venue: 'Block A',
    room: 'A204',
    category: 'Electrical',
    reportedBy: 'Lim Wei Jie',
    submittedAt: DateTime(2026, 11, 5, 9, 30),
    status: ReportStatus.resolved,
    description: 'The light tube above the whiteboard keeps flickering.',
  ),
];

final seedTasks = [
  Task(
    id: 'T-0087',
    title: 'Replace fan motor',
    reportId: 'R-0138',
    assignee: 'Ahmad Faiz',
    dueDate: DateTime(2026, 11, 20),
    status: TaskStatus.inProgress,
  ),
  Task(
    id: 'T-0086',
    title: 'Fix pipe leak',
    reportId: 'R-0139',
    assignee: 'Kumar Raj',
    dueDate: DateTime(2026, 11, 19),
    priority: TaskPriority.high,
    status: TaskStatus.pendingReview,
    completionNote:
        'Replaced the washer and resealed the joint. No more leaking after 30 min test.',
  ),
  Task(
    id: 'T-0085',
    title: 'Repair chair',
    reportId: 'R-0135',
    assignee: 'Siti Hajar',
    dueDate: DateTime(2026, 11, 18),
    priority: TaskPriority.low,
    status: TaskStatus.completed,
    completionNote: 'Tightened the leg bolts and replaced one missing screw.',
  ),
  Task(
    id: 'T-0084',
    title: 'Reset router',
    reportId: 'R-0133',
    dueDate: DateTime(2026, 11, 18), // open: nobody has self-assigned yet
  ),
  Task(
    id: 'T-0083',
    title: 'Clean aircon filter',
    reportId: 'R-0134',
    assignee: 'Kumar Raj',
    dueDate: DateTime(2026, 11, 17),
    status: TaskStatus.pendingReview,
    completionNote: 'Cleaned both filters. The unit is cooling normally again.',
  ),
  Task(
    id: 'T-0082',
    title: 'Replace light tube',
    reportId: 'R-0132',
    assignee: 'Siti Hajar',
    dueDate: DateTime(2026, 11, 16),
    priority: TaskPriority.low,
    status: TaskStatus.completed,
    completionNote: 'Replaced the tube and starter.',
  ),
];

final seedUsers = [
  AppUser(
    name: 'Lim Wei Jie',
    email: 'limwj-wm24@student.tarc.edu.my',
    role: UserRole.student,
    campusId: '24WMR09876',
    faculty: 'FOCS',
    joinedAt: DateTime(2026, 6, 3),
  ),
  AppUser(
    name: 'Dr. Nurul Aina',
    email: 'nurulaina@tarc.edu.my',
    role: UserRole.staff,
    campusId: 'S-01023',
    department: 'FOCS',
    joinedAt: DateTime(2024, 1, 15),
  ),
  AppUser(
    name: 'Kumar Raj',
    email: 'kumar.raj@tarc.edu.my',
    role: UserRole.maintenance,
    campusId: 'M-0031',
    department: 'Facilities Management',
    joinedAt: DateTime(2023, 8, 1),
  ),
  AppUser(
    name: 'Siti Hajar',
    email: 'siti.hajar@tarc.edu.my',
    role: UserRole.maintenance,
    campusId: 'M-0027',
    department: 'Facilities Management',
    joinedAt: DateTime(2023, 3, 1),
  ),
  AppUser(
    name: 'Tan Mei Ling',
    email: 'tanml-wp23@student.tarc.edu.my',
    role: UserRole.student,
    campusId: '23WMR04512',
    faculty: 'FAFB',
    joinedAt: DateTime(2025, 6, 2),
  ),
  AppUser(
    name: 'Ahmad Faiz',
    email: 'ahmad.faiz@tarc.edu.my',
    role: UserRole.maintenance,
    campusId: 'M-0019',
    department: 'Facilities Management',
    joinedAt: DateTime(2022, 9, 1),
  ),
  AppUser(
    name: 'Admin Office',
    email: adminEmail,
    role: UserRole.admin,
    campusId: 'A-00012',
    department: 'Facilities Management',
    joinedAt: DateTime(2022, 1, 3),
  ),
];

/// Logged-in admin until real auth exists.
const adminEmail = 'admin@tarc.edu.my';

const seedCategories = [
  ReportCategory(
    name: 'Electrical',
    description: 'Lights, fans, sockets, projectors',
  ),
  ReportCategory(name: 'Plumbing', description: 'Pipes, taps, toilets'),
  ReportCategory(name: 'Furniture', description: 'Chairs, tables, whiteboards'),
  ReportCategory(name: 'Air-cond', description: 'Aircon units and ventilation'),
  ReportCategory(name: 'Network', description: 'Wi-Fi and LAN ports'),
  ReportCategory(name: 'Cleanliness', description: 'Spills, rubbish, pests'),
];

const seedVenues = [
  Venue(
    name: 'Block A',
    description: 'Floors 1–4 · 32 rooms',
    latitude: 3.2161,
    longitude: 101.7262,
  ),
  Venue(
    name: 'Block D',
    description: 'Floors 1–3 · 24 rooms',
    latitude: 3.2155,
    longitude: 101.7265,
  ),
  Venue(
    name: 'Library',
    description: 'Levels 1–4',
    latitude: 3.2149,
    longitude: 101.7271,
  ),
  Venue(
    name: 'Cafeteria',
    description: 'Ground floor',
    latitude: 3.2152,
    longitude: 101.7278,
  ),
];

// ---- Not stored in the database ----

// Placeholders: the design only shows "Select a reason".
const reportRejectReasons = [
  'Duplicate report',
  'Not a facility issue',
  'Not enough detail',
  'Other',
];
const taskRejectReasons = [
  'Issue not fixed',
  'Work incomplete',
  'Proof photo unclear',
  'Other',
];

// CSV upload preview. Stays fake until a file picker + CSV parser are added.
const csvRows = [
  ('Tan Mei Ling', 'tanml-wp23@student.tarc.edu.my', 'Student', '23WMR04512'),
  ('Ong Jia Hui', 'ongjh-wm24@student.tarc.edu.my', 'Student', '24WMR01234'),
  ('Ravi Kumar', 'ravi.k@tarc.edu.my', 'Maintenance', 'M-0042'),
  ('(missing name)', 'row 9 · name is required', 'Error', ''),
  ('Chong Wai Kit', 'chongwk@tarc.edu.my', 'Staff', 'S-01088'),
  ('Lee Xin Yi', 'leexy@tarc', 'Error', '24WMR05521'),
];
const selectedCsvFile = (name: 'new_users_nov.csv', info: '24 rows · 3.2 KB');
// Totals for the whole CSV (csvRows above only shows the first few rows).
const csvCounts = (total: 24, valid: 22, errors: 2);
