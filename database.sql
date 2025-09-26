create database University

use University

Go


create table Students
(
student_id int primary key identity(1,1),
student_name nvarchar(50) not null,
birth_date date,
email nvarchar(50) unique not null
);


create table Courses
(
course_id int primary key identity(1,1),
course_code nvarchar(50) unique not null,
course_name nvarchar(50) not null,
credits int
);


create table Sections
(
section_id int primary key identity(1,1),
course_id int foreign key references Courses(course_id),
term nvarchar(50) not null,
capacity int check(capacity > 0),
enrolled_count int default 0
);


create table enrollments
(
enrollment_id int primary key identity(1,1),
student_id int foreign key references Students(student_id),
section_id int foreign key references Sections(section_id),
grade int check (grade between 0 and 100),
constraint student_section_unique unique ( student_id , section_id)
);


create table Payment
(
payment_id int primary key identity(1,1),
student_id int foreign key references Students(student_id),
amount decimal(10,2) check (amount > 0),
payment_date date default getdate()
);


create table audit_enrollment_grades
(
audit_id int primary key identity(1,1),
enrollment_id int,
old_grade int,
new_grade int,
changed_at datetime default getdate()
);

alter table audit_enrollment_grades
add constraint fk_audit_enrollments
foreign key (enrollment_id)
references enrollments(enrollment_id);


insert into Students (student_name, birth_date, email)
values 
('hazem khamis', '2005-09-18', 'hazem@email.com'),
('basmala rady', '2003-09-21', 'basmala@email.com'),
('yousef nour', '2001-12-01', 'nour@email.com');



insert into courses (course_code, course_name, credits)
values 
('cs101', 'intro to computer science', 3),
('db201', 'database systems', 3),
('ai301', 'artificial intelligence', 3);


insert into Sections (course_id, term, capacity)
values 
(1, 'fall 2025', 2),
(2, 'fall 2025', 3),
(3, 'fall 2025', 2);


insert into enrollments (student_id, section_id, grade)
values 
(1, 1, 85),
(2, 1, 92),
(3, 2, 76);


insert into Payment (student_id, amount)
values 
(1, 25000),
(2, 40000),
(3, 30000);



update enrollments
set grade = 95 where enrollment_id = 1;


delete from enrollments where enrollment_id = 3;




--GPA Calculator

create  function dbo.calculate_gpa2 (@student_id int)
returns decimal(3,2)
as
begin
    declare @gpa decimal(3,2);

    select @gpa = isnull(avg(
        case 
            when grade between 90 and 100 then 4.0
            when grade between 80 and 89  then 3.0
            when grade between 70 and 79  then 2.0
            when grade between 60 and 69  then 1.0
            else 0.0
        end
    ), 0.00)
    from dbo.enrollments
    where student_id = @student_id and grade is not null;

    return @gpa;
end;
go




--triger 1
create trigger before_enroll
on enrollments
instead of insert
as
begin
declare @section_id int, @student_id int;

select @section_id = section_id, @student_id = student_id from inserted;

declare @capacity int, @count int;
select @capacity = capacity, @count = enrolled_count 
from sections where section_id = @section_id;

if @count >= @capacity
   throw 50001, 'section is full. enrollment blocked.', 1;
else
   insert into enrollments(student_id, section_id, grade)
select student_id, section_id, grade from inserted;
end;
go


--triger 2
create trigger update_enrolled_count
on enrollments
after insert, delete
as
begin
   
--increase count after insert
if exists (select 1 from inserted)
update s
set s.enrolled_count = s.enrolled_count + 1
from sections s
join inserted i on s.section_id = i.section_id;

--decrease count after delete
if exists (select 1 from deleted)
update s
set s.enrolled_count = s.enrolled_count - 1
from sections s
join deleted d on s.section_id = d.section_id;
end;
go


-- triger 3
create trigger trg_audit_grades
on enrollments
after update
as
begin
insert into audit_enrollment_grades(enrollment_id, old_grade, new_grade)
select d.enrollment_id, d.grade, i.grade
from deleted d
join inserted i on d.enrollment_id = i.enrollment_id
where d.grade <> i.grade;

end;
go

insert into enrollments(student_id, section_id, grade)
values (3, 1, 88); 

insert into enrollments(student_id, section_id, grade)
values (1, 2, 75);

update enrollments
set grade = 90
where enrollment_id = 10;





--Show all sections with capacity and enrolled count.
select section_id, course_id, term, capacity, enrolled_count
from Sections;


--Show GPA for each student (using the GPA function).
select s.student_id, s.student_name,
       dbo.calculate_gpa2(s.student_id) as GPA from students s;


--Show grade change logs from the audit table.
select * from audit_enrollment_grades;


--Show a student’s enrollments (courses + grades).
select s.student_name, c.course_name, e.grade
from enrollments e
join students s on e.student_id = s.student_id
join sections sec on e.section_id = sec.section_id
join courses c on sec.course_id = c.course_id;


--Show total payments per student.
select s.student_name, sum(p.amount) as total_paid
from Payment p
join students s on p.student_id = s.student_id
group by s.student_name;
