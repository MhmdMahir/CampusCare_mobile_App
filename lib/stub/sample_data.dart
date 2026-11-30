import '../shared/models/app_user.dart';
import '../shared/models/category.dart';
import '../shared/models/report.dart';
import '../shared/models/task.dart';
import '../shared/models/task_submission.dart';
import '../shared/models/venue.dart';

String _id(int kind, int n) =>
    '0000000$kind-0000-4000-8000-${n.toString().padLeft(12, '0')}';

const adminEmail = 'admin@tarc.edu.my';

const _admin = '1000012';
const _limWeiJie = '2409876';
const _nurulAina = '1001023';
const _tanMeiLing = '2304512';
const _kumarRaj = '1000031';
const _sitiHajar = '1000027';
const _ahmadFaiz = '1000019';

final _electrical = _id(1, 1);
final _plumbing = _id(1, 2);
final _furniture = _id(1, 3);
final _aircond = _id(1, 4);
final _network = _id(1, 5);

final _d201 = _id(2, 1);
final _cafeteria = _id(2, 2);
final _b210 = _id(2, 3);
final _library = _id(2, 4);
final _d105 = _id(2, 5);
final _k305 = _id(2, 6);
final _a102 = _id(2, 7);
final _b105 = _id(2, 8);
final _k201 = _id(2, 9);
final _a204 = _id(2, 10);

final seedUsers = [
  AppUser(
    userId: _limWeiJie,
    name: 'Lim Wei Jie',
    email: 'limwj-wm24@student.tarc.edu.my',
    role: UserRole.student,
    createdAt: DateTime(2026, 6, 3),
  ),
  AppUser(
    userId: _nurulAina,
    name: 'Dr. Nurul Aina',
    email: 'nurulaina@tarc.edu.my',
    role: UserRole.staff,
    createdAt: DateTime(2024, 1, 15),
  ),
  AppUser(
    userId: _kumarRaj,
    name: 'Kumar Raj',
    email: 'kumar.raj@tarc.edu.my',
    role: UserRole.maintenance,
    createdAt: DateTime(2023, 8, 1),
  ),
  AppUser(
    userId: _sitiHajar,
    name: 'Siti Hajar',
    email: 'siti.hajar@tarc.edu.my',
    role: UserRole.maintenance,
    createdAt: DateTime(2023, 3, 1),
  ),
  AppUser(
    userId: _tanMeiLing,
    name: 'Tan Mei Ling',
    email: 'tanml-wp23@student.tarc.edu.my',
    role: UserRole.student,
    createdAt: DateTime(2025, 6, 2),
  ),
  AppUser(
    userId: _ahmadFaiz,
    name: 'Ahmad Faiz',
    email: 'ahmad.faiz@tarc.edu.my',
    role: UserRole.maintenance,
    createdAt: DateTime(2022, 9, 1),
  ),
  AppUser(
    userId: _admin,
    name: 'Admin Office',
    email: adminEmail,
    role: UserRole.admin,
    createdAt: DateTime(2022, 1, 3),
  ),
];

final seedCategories = [
  ReportCategory(
    id: _electrical,
    name: 'Electrical',
    description: 'Lights, fans, sockets, projectors',
  ),
  ReportCategory(
    id: _plumbing,
    name: 'Plumbing',
    description: 'Pipes, taps, toilets',
  ),
  ReportCategory(
    id: _furniture,
    name: 'Furniture',
    description: 'Chairs, tables, whiteboards',
  ),
  ReportCategory(
    id: _aircond,
    name: 'Air-cond',
    description: 'Aircon units and ventilation',
  ),
  ReportCategory(
    id: _network,
    name: 'Network',
    description: 'Wi-Fi and LAN ports',
  ),
  ReportCategory(
    id: _id(1, 6),
    name: 'Cleanliness',
    description: 'Spills, rubbish, pests',
  ),
];

final seedVenues = [
  Venue(
    id: _d201,
    building: 'Block D',
    floor: '2',
    roomCode: 'D201',
    latitude: 3.2155,
    longitude: 101.7265,
  ),
  Venue(
    id: _cafeteria,
    building: 'Cafeteria',
    latitude: 3.2152,
    longitude: 101.7278,
  ),
  Venue(
    id: _b210,
    building: 'Block B',
    floor: '2',
    roomCode: 'B210',
    latitude: 3.2158,
    longitude: 101.7268,
  ),
  Venue(
    id: _library,
    building: 'Library',
    floor: 'Level 2',
    latitude: 3.2149,
    longitude: 101.7271,
  ),
  Venue(
    id: _d105,
    building: 'Block D',
    floor: '1',
    roomCode: 'D105',
    latitude: 3.2155,
    longitude: 101.7265,
  ),
  Venue(
    id: _k305,
    building: 'Block K',
    floor: '3',
    roomCode: 'K305',
    latitude: 3.2150,
    longitude: 101.7260,
  ),
  Venue(
    id: _a102,
    building: 'Block A',
    floor: '1',
    roomCode: 'A102',
    latitude: 3.2161,
    longitude: 101.7262,
  ),
  Venue(
    id: _b105,
    building: 'Block B',
    floor: '1',
    roomCode: 'B105',
    latitude: 3.2158,
    longitude: 101.7268,
  ),
  Venue(
    id: _k201,
    building: 'Block K',
    floor: '2',
    roomCode: 'K201',
    latitude: 3.2150,
    longitude: 101.7260,
  ),
  Venue(
    id: _a204,
    building: 'Block A',
    floor: '2',
    roomCode: 'A204',
    latitude: 3.2161,
    longitude: 101.7262,
  ),
];

final seedReports = [
  Report(
    id: _id(3, 142),
    reporterId: _limWeiJie,
    categoryId: _electrical,
    venueId: _d201,
    title: 'Broken ceiling fan',
    description:
        'The ceiling fan at the back of the room wobbles and makes a grinding noise when switched on.',
    createdAt: DateTime(2026, 11, 12, 10, 24),
  ),
  Report(
    id: _id(3, 141),
    reporterId: _tanMeiLing,
    categoryId: _network,
    venueId: _cafeteria,
    title: 'Wi-Fi keeps dropping',
    description: 'Wi-Fi disconnects every few minutes near the back tables.',
    createdAt: DateTime(2026, 11, 11, 14, 30),
  ),
  Report(
    id: _id(3, 140),
    reporterId: _nurulAina,
    categoryId: _aircond,
    venueId: _b210,
    title: 'Aircon dripping water',
    description: 'Water drips from the aircon unit onto the front desks.',
    createdAt: DateTime(2026, 11, 11, 8, 15),
  ),
  Report(
    id: _id(3, 139),
    reporterId: _tanMeiLing,
    categoryId: _plumbing,
    venueId: _library,
    title: 'Leaking pipe in washroom',
    description:
        'The pipe under the sink in the washroom is leaking onto the floor.',
    status: ReportStatus.inProgress,
    reviewedBy: _admin,
    createdAt: DateTime(2026, 11, 10, 9, 5),
  ),
  Report(
    id: _id(3, 138),
    reporterId: _nurulAina,
    categoryId: _electrical,
    venueId: _d105,
    title: 'Noisy ceiling fan',
    description: 'The fan motor hums loudly during lectures.',
    status: ReportStatus.inProgress,
    reviewedBy: _admin,
    createdAt: DateTime(2026, 11, 9, 16, 40),
  ),
  Report(
    id: _id(3, 137),
    reporterId: _nurulAina,
    categoryId: _electrical,
    venueId: _k305,
    title: 'Projector not working',
    description: 'The projector does not turn on.',
    status: ReportStatus.invalid,
    rejectionReason: 'Duplicate report',
    reviewedBy: _admin,
    createdAt: DateTime(2026, 11, 9, 11, 0),
  ),
  Report(
    id: _id(3, 135),
    reporterId: _limWeiJie,
    categoryId: _furniture,
    venueId: _a102,
    title: 'Wobbly chair',
    description: 'One of the chairs in the second row has a loose leg.',
    status: ReportStatus.resolved,
    reviewedBy: _admin,
    createdAt: DateTime(2026, 11, 8, 13, 20),
  ),
  Report(
    id: _id(3, 134),
    reporterId: _limWeiJie,
    categoryId: _aircond,
    venueId: _b105,
    title: 'Aircon not cold',
    description: 'The aircon is running but the room stays warm.',
    status: ReportStatus.inProgress,
    reviewedBy: _admin,
    createdAt: DateTime(2026, 11, 7, 10, 10),
  ),
  Report(
    id: _id(3, 133),
    reporterId: _tanMeiLing,
    categoryId: _network,
    venueId: _k201,
    title: 'No internet in lab',
    description: 'None of the lab PCs can connect to the internet.',
    status: ReportStatus.inProgress,
    reviewedBy: _admin,
    createdAt: DateTime(2026, 11, 6, 15, 45),
  ),
  Report(
    id: _id(3, 132),
    reporterId: _limWeiJie,
    categoryId: _electrical,
    venueId: _a204,
    title: 'Flickering light',
    description: 'The light tube above the whiteboard keeps flickering.',
    status: ReportStatus.resolved,
    reviewedBy: _admin,
    createdAt: DateTime(2026, 11, 5, 9, 30),
  ),
];

final seedTasks = [
  Task(
    id: _id(4, 87),
    reportId: _id(3, 138),
    createdBy: _admin,
    assignedTo: _ahmadFaiz,
    description: 'Replace the fan motor.',
    dueDate: DateTime(2026, 11, 20),
    status: TaskStatus.assigned,
    createdAt: DateTime(2026, 11, 14, 9),
  ),
  Task(
    id: _id(4, 86),
    reportId: _id(3, 139),
    createdBy: _admin,
    assignedTo: _kumarRaj,
    description: 'Fix the pipe leak.',
    dueDate: DateTime(2026, 11, 19),
    priority: TaskPriority.high,
    status: TaskStatus.pendingReview,
    createdAt: DateTime(2026, 11, 13, 9),
  ),
  Task(
    id: _id(4, 85),
    reportId: _id(3, 135),
    createdBy: _admin,
    assignedTo: _sitiHajar,
    description: 'Repair the chair.',
    dueDate: DateTime(2026, 11, 18),
    priority: TaskPriority.low,
    status: TaskStatus.completed,
    createdAt: DateTime(2026, 11, 12, 9),
    completedAt: DateTime(2026, 11, 16, 11),
  ),
  Task(
    id: _id(4, 84),
    reportId: _id(3, 133),
    createdBy: _admin,
    description: 'Reset the router.',
    dueDate: DateTime(2026, 11, 18),
    createdAt: DateTime(2026, 11, 11, 9),
  ),
  Task(
    id: _id(4, 83),
    reportId: _id(3, 134),
    createdBy: _admin,
    assignedTo: _kumarRaj,
    description: 'Clean the aircon filter.',
    dueDate: DateTime(2026, 11, 17),
    status: TaskStatus.pendingReview,
    createdAt: DateTime(2026, 11, 10, 9),
  ),
  Task(
    id: _id(4, 82),
    reportId: _id(3, 132),
    createdBy: _admin,
    assignedTo: _sitiHajar,
    description: 'Replace the light tube.',
    dueDate: DateTime(2026, 11, 16),
    priority: TaskPriority.low,
    status: TaskStatus.completed,
    createdAt: DateTime(2026, 11, 9, 9),
    completedAt: DateTime(2026, 11, 14, 11),
  ),
];

final seedSubmissions = [
  TaskSubmission(
    id: _id(5, 1),
    taskId: _id(4, 86),
    submittedBy: _kumarRaj,
    details:
        'Replaced the washer and resealed the joint. No more leaking after 30 min test.',
    submittedAt: DateTime(2026, 11, 17, 14),
  ),
  TaskSubmission(
    id: _id(5, 2),
    taskId: _id(4, 85),
    submittedBy: _sitiHajar,
    details: 'Tightened the leg bolts and replaced one missing screw.',
    submittedAt: DateTime(2026, 11, 15, 16),
    status: SubmissionStatus.approved,
    reviewedBy: _admin,
    reviewedAt: DateTime(2026, 11, 16, 11),
  ),
  TaskSubmission(
    id: _id(5, 3),
    taskId: _id(4, 83),
    submittedBy: _kumarRaj,
    details: 'Cleaned both filters. The unit is cooling normally again.',
    submittedAt: DateTime(2026, 11, 16, 10),
  ),
  TaskSubmission(
    id: _id(5, 4),
    taskId: _id(4, 82),
    submittedBy: _sitiHajar,
    details: 'Replaced the tube and starter.',
    submittedAt: DateTime(2026, 11, 13, 15),
    status: SubmissionStatus.approved,
    reviewedBy: _admin,
    reviewedAt: DateTime(2026, 11, 14, 11),
  ),
];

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
