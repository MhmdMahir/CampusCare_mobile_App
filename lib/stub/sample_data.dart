// Sample data copied from the Figma design.
// Replace with real data (API / database) later.

const dashboardStats = [
  ('12', 'Pending reports'),
  ('5', 'Tasks to review'),
  ('48', 'Total reports'),
  ('31', 'Completed tasks'),
];

const recentReports = [
  ('Broken ceiling fan', 'Block D · D201 · Electrical', 'Pending'),
  ('Leaking pipe in washroom', 'Library · Level 2 · Plumbing', 'Approved'),
];

const recentTasks = [
  ('T-0087 · Replace fan motor', 'Ahmad · due 20 Nov', 'In progress'),
  ('T-0086 · Fix pipe leak', 'Kumar · due 19 Nov', 'Pending review'),
];

const users = [
  ('Lim Wei Jie', 'limwj-wm24@student.tarc.edu.my', 'Student'),
  ('Dr. Nurul Aina', 'nurulaina@tarc.edu.my', 'Staff'),
  ('Kumar Raj', 'kumar.raj@tarc.edu.my', 'Maintenance'),
  ('Siti Hajar', 'siti.hajar@tarc.edu.my', 'Maintenance'),
  ('Tan Mei Ling', 'tanml-wp23@student.tarc.edu.my', 'Student'),
  ('Ahmad Faiz', 'ahmad.faiz@tarc.edu.my', 'Maintenance'),
  ('Admin Office', 'admin@tarc.edu.my', 'Admin'),
];

const venues = [
  ('Block A', 'Floors 1–4 · 32 rooms'),
  ('Block D', 'Floors 1–3 · 24 rooms'),
  ('Library', 'Levels 1–4'),
  ('Cafeteria', 'Ground floor'),
];

const categories = [
  ('Electrical', 'Lights, fans, sockets, projectors'),
  ('Plumbing', 'Pipes, taps, toilets'),
  ('Furniture', 'Chairs, tables, whiteboards'),
  ('Air-cond', 'Aircon units and ventilation'),
  ('Network', 'Wi-Fi and LAN ports'),
  ('Cleanliness', 'Spills, rubbish, pests'),
];

const csvRows = [
  ('Tan Mei Ling', 'tanml-wp23@student.tarc.edu.my', 'Student'),
  ('Ong Jia Hui', 'ongjh-wm24@student.tarc.edu.my', 'Student'),
  ('Ravi Kumar', 'ravi.k@tarc.edu.my', 'Maintenance'),
  ('(missing name)', 'row 9 · name is required', 'Error'),
  ('Chong Wai Kit', 'chongwk@tarc.edu.my', 'Staff'),
  ('Lee Xin Yi', 'leexy@tarc', 'Error'),
];

const allReports = [
  ('Broken ceiling fan', 'Block D · D201 · Electrical', 'Pending'),
  ('Leaking pipe in washroom', 'Library · Level 2 · Plumbing', 'Approved'),
  ('Projector not working', 'Block K · K305 · Electrical', 'Rejected'),
  ('Wobbly chair', 'Block A · A102 · Furniture', 'Approved'),
  ('Wi-Fi keeps dropping', 'Cafeteria · Network', 'Pending'),
  ('Aircon dripping water', 'Block B · B210 · Air-cond', 'Pending'),
];

const allTasks = [
  ('T-0087 · Replace fan motor', 'Ahmad · due 20 Nov', 'In progress'),
  ('T-0086 · Fix pipe leak', 'Kumar · due 19 Nov', 'Pending review'),
  ('T-0085 · Repair chair', 'Siti · due 18 Nov', 'Completed'),
  ('T-0084 · Reset router', 'Ahmad · due 18 Nov', 'Assigned'),
  ('T-0083 · Clean aircon filter', 'Kumar · due 17 Nov', 'Pending review'),
  ('T-0082 · Replace light tube', 'Siti · due 16 Nov', 'Completed'),
];

const pendingReports = [
  ('Broken ceiling fan', 'Block D · D201 · Electrical'),
  ('Wi-Fi keeps dropping', 'Cafeteria · Network'),
  ('Aircon dripping water', 'Block B · B210 · Air-cond'),
];

const pendingTasks = [
  ('T-0086 · Fix pipe leak', 'Kumar · due 19 Nov'),
  ('T-0083 · Clean aircon filter', 'Kumar · due 17 Nov'),
];

// ---- Detail pages ----

const sampleReport = (
  title: 'Broken ceiling fan',
  fields: [
    ('Report ID', 'R-0142'),
    ('Category', 'Electrical'),
    ('Venue', 'Block D · D201'),
    ('Reported by', 'Lim Wei Jie'),
    ('Submitted', '12 Nov 2026, 10:24'),
  ],
  description:
      'The ceiling fan at the back of the room wobbles and makes a grinding noise when switched on.',
);

const sampleTask = (
  id: 'T-0086',
  reportId: 'R-0139',
  title: 'T-0086 · Fix pipe leak',
  fields: [
    ('Report', 'R-0139 · Leaking pipe'),
    ('Venue', 'Library · Level 2'),
    ('Assigned to', 'Kumar'),
    ('Priority', 'High'),
    ('Due date', '19 Nov 2026'),
  ],
  proof:
      'Replaced the washer and resealed the joint. No more leaking after 30 min test.',
);

const sampleUser = (
  name: 'Lim Wei Jie',
  email: 'limwj-wm24@student.tarc.edu.my',
  fields: [
    ('Role', 'Student'),
    ('Student ID', '24WMR09876'),
    ('Faculty', 'FOCS'),
    ('Joined', '3 Jun 2026'),
    ('Reports submitted', '4'),
  ],
);

const adminProfile = (
  name: 'Admin Office',
  email: 'admin@tarc.edu.my',
  fields: [
    ('Name', 'Admin Office'),
    ('Email', 'admin@tarc.edu.my'),
    ('Role', 'Admin'),
    ('Staff ID', 'A-00012'),
    ('Department', 'Facilities Management'),
  ],
);

// ---- Forms ----

const maintenanceStaff = ['Ahmad', 'Kumar', 'Siti'];

// Summary cards at the top of the review forms: (title, subtitle).
const rejectReportSummary = (
  'R-0142 · Broken ceiling fan',
  'Block D · D201 · Lim Wei Jie',
);
const createTaskSummary = (
  'R-0142 · Broken ceiling fan',
  'Block D · D201 · Electrical',
);
const rejectTaskSummary = (
  'T-0086 · Fix pipe leak',
  'Kumar · Library · Level 2',
);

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

// ---- Account CSV upload ----

const selectedCsvFile = (name: 'new_users_nov.csv', info: '24 rows · 3.2 KB');

// Totals for the whole CSV (csvRows above only shows the first few rows).
const csvCounts = (total: 24, valid: 22, errors: 2);

// ---- Venue form ----

const sampleVenueCoordinates = '3.2155° N, 101.7265° E';
