import 'package:flutter/material.dart';

enum FieldType {
  text,
  number,
  money,
  date,
  time,
  dropdown,
  fk,
  photo,
  multiline,
}

class FieldDef {
  final String name;
  final String label;
  final FieldType type;
  final List<String> options;
  final String? fkTable;
  final String? fkLabel;
  final bool required;
  const FieldDef(
    this.name,
    this.label, {
    this.type = FieldType.text,
    this.options = const [],
    this.fkTable,
    this.fkLabel,
    this.required = false,
  });
}

class EntityDef {
  final String module;
  final String table;
  final String title;
  final IconData icon;
  final List<FieldDef> fields;
  final List<String> searchCols;
  final String subtitleField;
  const EntityDef({
    required this.module,
    required this.table,
    required this.title,
    required this.icon,
    required this.fields,
    this.searchCols = const ['name'],
    this.subtitleField = '',
  });
}

const _days = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

final entities = <String, EntityDef>{
  'students': EntityDef(
    module: 'students',
    table: 'students',
    title: 'Students',
    icon: Icons.school,
    searchCols: ['name', 'reg_no', 'phone'],
    subtitleField: 'reg_no',
    fields: [
      FieldDef('name', 'Student Name', required: true),
      FieldDef('reg_no', 'Registration Number'),
      FieldDef('phone', 'Phone'),
      FieldDef('email', 'Email'),
      FieldDef('guardian_name', 'Guardian Name'),
      FieldDef('guardian_phone', 'Guardian Phone'),
      FieldDef('address', 'Address', type: FieldType.multiline),
      FieldDef('dob', 'Date of Birth', type: FieldType.date),
      FieldDef(
        'gender',
        'Gender',
        type: FieldType.dropdown,
        options: ['Male', 'Female', 'Other'],
      ),
      FieldDef(
        'course_id',
        'Course',
        type: FieldType.fk,
        fkTable: 'courses',
        fkLabel: 'name',
      ),
      FieldDef(
        'batch_id',
        'Batch',
        type: FieldType.fk,
        fkTable: 'batches',
        fkLabel: 'name',
      ),
      FieldDef('admission_date', 'Admission Date', type: FieldType.date),
      FieldDef(
        'status',
        'Status',
        type: FieldType.dropdown,
        options: ['Active', 'Inactive', 'Completed', 'Left'],
      ),
      FieldDef('photo_path', 'Photo', type: FieldType.photo),
      FieldDef('documents', 'Documents (notes)', type: FieldType.multiline),
    ],
  ),
  'admissions': EntityDef(
    module: 'admissions',
    table: 'admissions',
    title: 'Admissions',
    icon: Icons.how_to_reg,
    searchCols: ['applicant_name', 'phone'],
    subtitleField: 'status',
    fields: [
      FieldDef('applicant_name', 'Applicant Name', required: true),
      FieldDef('phone', 'Phone'),
      FieldDef('guardian_name', 'Guardian Name'),
      FieldDef(
        'course_id',
        'Course',
        type: FieldType.fk,
        fkTable: 'courses',
        fkLabel: 'name',
      ),
      FieldDef(
        'batch_id',
        'Batch',
        type: FieldType.fk,
        fkTable: 'batches',
        fkLabel: 'name',
      ),
      FieldDef('admission_fee', 'Admission Fee', type: FieldType.money),
      FieldDef(
        'documents_verified',
        'Documents Verified',
        type: FieldType.dropdown,
        options: ['No', 'Yes'],
      ),
      FieldDef(
        'status',
        'Status',
        type: FieldType.dropdown,
        options: ['Pending', 'Approved', 'Rejected'],
      ),
      FieldDef('applied_date', 'Applied Date', type: FieldType.date),
      FieldDef('notes', 'Notes', type: FieldType.multiline),
    ],
  ),
  'departments': EntityDef(
    module: 'courses',
    table: 'departments',
    title: 'Departments',
    icon: Icons.account_tree,
    fields: [
      FieldDef('name', 'Department Name', required: true),
      FieldDef('description', 'Description', type: FieldType.multiline),
    ],
  ),
  'courses': EntityDef(
    module: 'courses',
    table: 'courses',
    title: 'Courses',
    icon: Icons.menu_book,
    searchCols: ['name', 'category'],
    subtitleField: 'category',
    fields: [
      FieldDef('name', 'Course Name', required: true),
      FieldDef(
        'department_id',
        'Department',
        type: FieldType.fk,
        fkTable: 'departments',
        fkLabel: 'name',
      ),
      FieldDef('duration', 'Duration'),
      FieldDef('fee', 'Course Fee', type: FieldType.money),
      FieldDef('category', 'Category'),
      FieldDef(
        'teacher_id',
        'Teacher',
        type: FieldType.fk,
        fkTable: 'teachers',
        fkLabel: 'name',
      ),
      FieldDef('description', 'Description', type: FieldType.multiline),
      FieldDef(
        'status',
        'Status',
        type: FieldType.dropdown,
        options: ['Active', 'Inactive'],
      ),
    ],
  ),
  'batches': EntityDef(
    module: 'batches',
    table: 'batches',
    title: 'Batches',
    icon: Icons.groups,
    searchCols: ['name', 'code'],
    subtitleField: 'timing',
    fields: [
      FieldDef('name', 'Batch Name', required: true),
      FieldDef('code', 'Batch Code'),
      FieldDef(
        'course_id',
        'Course',
        type: FieldType.fk,
        fkTable: 'courses',
        fkLabel: 'name',
      ),
      FieldDef(
        'teacher_id',
        'Teacher',
        type: FieldType.fk,
        fkTable: 'teachers',
        fkLabel: 'name',
      ),
      FieldDef('start_date', 'Start Date', type: FieldType.date),
      FieldDef('end_date', 'End Date', type: FieldType.date),
      FieldDef('timing', 'Timing (e.g. 4:00 PM - 5:30 PM)'),
      FieldDef('days', 'Days (e.g. Mon, Wed, Fri)'),
      FieldDef('capacity', 'Capacity', type: FieldType.number),
      FieldDef('classroom', 'Classroom'),
      FieldDef(
        'status',
        'Status',
        type: FieldType.dropdown,
        options: ['Active', 'Completed', 'Inactive'],
      ),
    ],
  ),
  'teachers': EntityDef(
    module: 'teachers',
    table: 'teachers',
    title: 'Teachers',
    icon: Icons.person,
    searchCols: ['name', 'phone', 'subjects'],
    subtitleField: 'subjects',
    fields: [
      FieldDef('name', 'Teacher Name', required: true),
      FieldDef('phone', 'Phone'),
      FieldDef('email', 'Email'),
      FieldDef('qualification', 'Qualification'),
      FieldDef('subjects', 'Subjects'),
      FieldDef('salary', 'Monthly Salary', type: FieldType.money),
      FieldDef('joined_date', 'Joined Date', type: FieldType.date),
      FieldDef(
        'status',
        'Status',
        type: FieldType.dropdown,
        options: ['Active', 'Inactive', 'Left'],
      ),
    ],
  ),
  'staff': EntityDef(
    module: 'teachers',
    table: 'staff',
    title: 'Staff',
    icon: Icons.badge,
    searchCols: ['name', 'role_title'],
    subtitleField: 'role_title',
    fields: [
      FieldDef('name', 'Staff Name', required: true),
      FieldDef('role_title', 'Job Title'),
      FieldDef('phone', 'Phone'),
      FieldDef('email', 'Email'),
      FieldDef('salary', 'Monthly Salary', type: FieldType.money),
      FieldDef('joined_date', 'Joined Date', type: FieldType.date),
      FieldDef(
        'status',
        'Status',
        type: FieldType.dropdown,
        options: ['Active', 'Inactive', 'Left'],
      ),
    ],
  ),
  'leaves': EntityDef(
    module: 'teachers',
    table: 'leaves',
    title: 'Leave Requests',
    icon: Icons.event_busy,
    searchCols: ['person_name'],
    subtitleField: 'status',
    fields: [
      FieldDef('person_name', 'Person Name', required: true),
      FieldDef(
        'person_type',
        'Person Type',
        type: FieldType.dropdown,
        options: ['Teacher', 'Staff'],
      ),
      FieldDef('from_date', 'From Date', type: FieldType.date),
      FieldDef('to_date', 'To Date', type: FieldType.date),
      FieldDef('reason', 'Reason', type: FieldType.multiline),
      FieldDef(
        'status',
        'Status',
        type: FieldType.dropdown,
        options: ['Pending', 'Approved', 'Rejected'],
      ),
    ],
  ),
  'salaries': EntityDef(
    module: 'teachers',
    table: 'salaries',
    title: 'Salary Records',
    icon: Icons.payments,
    searchCols: ['person_name', 'month'],
    subtitleField: 'month',
    fields: [
      FieldDef('person_name', 'Person Name', required: true),
      FieldDef(
        'person_type',
        'Person Type',
        type: FieldType.dropdown,
        options: ['Teacher', 'Staff'],
      ),
      FieldDef('month', 'Month (YYYY-MM)'),
      FieldDef('amount', 'Amount', type: FieldType.money),
      FieldDef('paid_date', 'Paid Date', type: FieldType.date),
      FieldDef(
        'method',
        'Method',
        type: FieldType.dropdown,
        options: ['Cash', 'Bank Transfer', 'JazzCash', 'EasyPaisa'],
      ),
      FieldDef(
        'status',
        'Status',
        type: FieldType.dropdown,
        options: ['Paid', 'Pending'],
      ),
    ],
  ),
  'exams': EntityDef(
    module: 'exams',
    table: 'exams',
    title: 'Examinations',
    icon: Icons.assignment,
    searchCols: ['name'],
    subtitleField: 'exam_date',
    fields: [
      FieldDef('name', 'Exam Name', required: true),
      FieldDef(
        'batch_id',
        'Batch',
        type: FieldType.fk,
        fkTable: 'batches',
        fkLabel: 'name',
      ),
      FieldDef(
        'course_id',
        'Course',
        type: FieldType.fk,
        fkTable: 'courses',
        fkLabel: 'name',
      ),
      FieldDef('exam_date', 'Exam Date', type: FieldType.date),
      FieldDef(
        'status',
        'Status',
        type: FieldType.dropdown,
        options: ['Upcoming', 'Ongoing', 'Completed'],
      ),
    ],
  ),
  'subjects': EntityDef(
    module: 'exams',
    table: 'subjects',
    title: 'Subjects',
    icon: Icons.subject,
    fields: [
      FieldDef('name', 'Subject Name', required: true),
      FieldDef(
        'course_id',
        'Course',
        type: FieldType.fk,
        fkTable: 'courses',
        fkLabel: 'name',
      ),
      FieldDef('total_marks', 'Total Marks', type: FieldType.number),
      FieldDef('passing_marks', 'Passing Marks', type: FieldType.number),
      FieldDef(
        'teacher_id',
        'Teacher',
        type: FieldType.fk,
        fkTable: 'teachers',
        fkLabel: 'name',
      ),
    ],
  ),
  'timetable': EntityDef(
    module: 'timetable',
    table: 'timetable',
    title: 'Timetable',
    icon: Icons.schedule,
    searchCols: ['day', 'subject', 'classroom'],
    subtitleField: 'subject',
    fields: [
      FieldDef(
        'day',
        'Day',
        type: FieldType.dropdown,
        options: _days,
        required: true,
      ),
      FieldDef(
        'start_time',
        'Start Time (HH:mm 24h)',
        type: FieldType.time,
        required: true,
      ),
      FieldDef(
        'end_time',
        'End Time (HH:mm 24h)',
        type: FieldType.time,
        required: true,
      ),
      FieldDef(
        'batch_id',
        'Batch',
        type: FieldType.fk,
        fkTable: 'batches',
        fkLabel: 'name',
      ),
      FieldDef(
        'course_id',
        'Course',
        type: FieldType.fk,
        fkTable: 'courses',
        fkLabel: 'name',
      ),
      FieldDef(
        'teacher_id',
        'Teacher',
        type: FieldType.fk,
        fkTable: 'teachers',
        fkLabel: 'name',
      ),
      FieldDef('subject', 'Subject'),
      FieldDef('classroom', 'Classroom'),
    ],
  ),
  'notifications': EntityDef(
    module: 'notifications',
    table: 'notifications',
    title: 'Notifications',
    icon: Icons.notifications,
    searchCols: ['title', 'message'],
    subtitleField: 'type',
    fields: [
      FieldDef('title', 'Title', required: true),
      FieldDef('message', 'Message', type: FieldType.multiline),
      FieldDef(
        'type',
        'Type',
        type: FieldType.dropdown,
        options: [
          'Announcement',
          'Fee Reminder',
          'Exam Notice',
          'Schedule Change',
          'Important',
        ],
      ),
      FieldDef(
        'audience',
        'Audience',
        type: FieldType.dropdown,
        options: ['All', 'Students', 'Teachers', 'Staff'],
      ),
    ],
  ),
};

class ModuleDef {
  final String id;
  final String title;
  final IconData icon;
  const ModuleDef(this.id, this.title, this.icon);
}

const modules = <ModuleDef>[
  ModuleDef('dashboard', 'Dashboard', Icons.dashboard),
  ModuleDef('students', 'Students', Icons.school),
  ModuleDef('admissions', 'Admissions', Icons.how_to_reg),
  ModuleDef('courses', 'Courses & Departments', Icons.menu_book),
  ModuleDef('batches', 'Batches', Icons.groups),
  ModuleDef('teachers', 'Teachers & Staff', Icons.person),
  ModuleDef('attendance', 'Attendance', Icons.fact_check),
  ModuleDef('fees', 'Fee Management', Icons.payments),
  ModuleDef('exams', 'Exams & Results', Icons.assignment),
  ModuleDef('marks', 'Enter Marks', Icons.grading),
  ModuleDef('timetable', 'Timetable', Icons.schedule),
  ModuleDef('idcards', 'Student ID Cards', Icons.badge),
  ModuleDef('notifications', 'Notifications', Icons.notifications),
  ModuleDef('reports', 'Reports & Analytics', Icons.bar_chart),
  ModuleDef('users', 'Users & Roles', Icons.admin_panel_settings),
  ModuleDef('settings', 'Settings & Backup', Icons.settings),
];
