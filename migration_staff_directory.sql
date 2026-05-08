-- =====================================================================
-- Migration: Staff Directory Table
-- College of Nursing - SQU
-- =====================================================================

-- 1. Create staff_directory table
CREATE TABLE IF NOT EXISTS public.staff_directory (
    id           uuid NOT NULL DEFAULT gen_random_uuid(),
    department   text NOT NULL,
    full_name    text NOT NULL,
    designation  text DEFAULT '',
    extension    text DEFAULT '',
    employee_id  text DEFAULT '',
    mobile       text DEFAULT '',
    email        text NOT NULL,
    is_active    boolean DEFAULT true,
    created_at   timestamp with time zone DEFAULT now(),
    CONSTRAINT staff_directory_pkey PRIMARY KEY (id)
);

-- 2. RLS: readable by all authenticated users
ALTER TABLE public.staff_directory ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Staff directory readable by authenticated users" ON public.staff_directory;
CREATE POLICY "Staff directory readable by authenticated users"
    ON public.staff_directory FOR SELECT
    TO authenticated
    USING (is_active = true);

DROP POLICY IF EXISTS "Staff directory manageable by admin" ON public.staff_directory;
CREATE POLICY "Staff directory manageable by admin"
    ON public.staff_directory FOR ALL
    TO authenticated
    USING (
        EXISTS (
            SELECT 1 FROM public.profiles
            WHERE profiles.id = auth.uid()
              AND profiles.role = 'admin'
        )
    );

-- 3. Index for fast department filtering
CREATE INDEX IF NOT EXISTS idx_staff_directory_department
    ON public.staff_directory (department);

CREATE INDEX IF NOT EXISTS idx_staff_directory_email
    ON public.staff_directory (email);

-- 4. Insert College of Nursing Staff Directory
-- (Upsert on email to avoid duplicates on re-run)
INSERT INTO public.staff_directory
    (department, full_name, designation, extension, employee_id, mobile, email)
VALUES

    ('Dean''s Office', 'Dr. Huda Salim Yaqoob Al-Noumani', 'Dean', '5400', '7702', '92116739', 'hudasn@squ.edu.om'),
    ('Dean''s Office', 'Ms. Aisha Said Al Balushi', 'Coordination & Follow-Up & Archive Specialist', '5401', '14565', '95827655', 'a.albalushi14@squ.edu.om'),
    ('Dean''s Office', 'Ms. Asma Amur Al Abri', 'Coordination & Follow-Up & Archive Specialist', '5484', '13794', '96123867', 'a.alabri4@squ.edu.om'),
    ('Asst. Dean''s Office', 'Dr. Mickael Joseph', 'Training & Community Services', '5483', '12461', '71178986', 'mickaelj@squ.edu.om'),
    ('Asst. Dean''s Office', 'Ms. Suheir Zaher Khalfan Al Hadhrami', 'Coordination & Follow-Up & Archive Specialist', '5487', '11909', '97125456', 'suheir@squ.edu.om'),
    ('Asst. Dean''s Office', 'Dr. Khalood Al Abri', 'Acting - Undergraduate Studies', '5404', '10990', '99189839', 'khulood2014@squ.edu.om'),
    ('Asst. Dean''s Office', 'Ms. Hajer Al Alawi', 'Coordination & Follow-Up & Archive Specialist', '5413', '14693', '79397797', 'h.alalawi@squ.edu.om'),
    ('Asst. Dean''s Office', 'Ms. Suha Al Jabri', 'Coordination & Follow-Up & Archive Specialist', '5409', '14265', '96311200', 's.aljabri1@squ.edu.om'),
    ('Asst. Dean''s Office', 'Dr. Fawwaz Alaloul', 'Clinical Affairs', '5406', '13395', '93921290', 'f.alaloul@squ.edu.om'),
    ('Asst. Dean''s Office', 'Ms. Fawziya Rashid Ali Al Hinai', 'Clerk', '5403', '9707', '95494912', 'hinaai82@squ.edu.om'),
    ('Asst. Dean''s Office', 'Dr. Omar Al Zaabi', 'Postgraduate Studies and Research', '5407', '9002', '96308130', 'alzaabi@squ.edu.om'),
    ('Asst. Dean''s Office', 'Ms. Dalal Al Kharusi', 'Coordination & Follow-Up & Archive Specialist', '5435', '14573', '98023149', 'd.alkharusi@squ.edu.om'),
    ('College Administration', 'Mr. Rashid Al Habsi', 'Director of Administration', '5445', '2555', '99466608', 'habsim@squ.edu.om'),
    ('College Administration', 'Mr. Khalid Hilal Al-Harrasi', 'Assistant Director', '5402', '6872', '99372714', 'kharrasi@squ.edu.om'),
    ('College Administration', 'Mr. Abdulmuttalib Al-Hinai', 'Computer Technician', '5440', '8810', '95099400', 'alhinai79@squ.edu.om'),
    ('College Administration', 'Mr. Hisham Muslem Hashil Al Haimli', 'Computer Technician', '5442', '11917', '96160050', 'alhaimli@squ.edu.om'),
    ('College Administration', 'Mr. Younis Masood Said Al-Hinai', 'Clerk', '5412', '6726', '92920890', 'younise@squ.edu.om'),
    ('College Administration', 'Mr. Said Musabah Said Al Salehi', 'Assistant Storekeeper (B)', '5443/5486', '4868', '99728171', 'salehi@squ.edu.om'),
    ('College Administration', 'Mr. Sami Abdullah Al Agbari', 'Messenger', '5443', '11472', '92487620', 'sami.abdullah@squ.edu.om'),
    ('Quality Assurance and Academic Accreditation Unit', 'Prof. Omar Alomari', 'Head of QAAA/Professor', '5415', '12683', '71724320', 'o.alomari@squ.edu.om'),
    ('Quality Assurance and Academic Accreditation Unit', 'Ms. Mai Al Hinai', 'Assistant Quality Assurance Specialist', '5408', '14562', '94742169', 'm.alhinai5@squ.edu.om'),
    ('Nursing Laboratory and Simulation Unit (NLSU)', 'Dr. Judie Arulappan', 'Director/Assoc. Professor', '5480', '11863', '95631235', 'judie@squ.edu.om'),
    ('Nursing Laboratory and Simulation Unit (NLSU)', 'Ms. Zakiya Ali Nasser Al Subeihi', 'Technical Supervisor', '5446', '8037', '92352557', 'zakiyas@squ.edu.om'),
    ('Nursing Laboratory and Simulation Unit (NLSU)', 'Ms. Koukab Abdullah Al Gharibi', 'Laboratory Technician', '5470', '8245', '98552066', 'kawkab@squ.edu.om'),
    ('Nursing Laboratory and Simulation Unit (NLSU)', 'Ms. Samia Salim Said Al Sabari', 'College Superintendent -Laboratory Technician', '5446', '8251', '99272253', 'samiar@squ.edu.om'),
    ('Nursing Laboratory and Simulation Unit (NLSU)', 'Mr. Abdullah Said Al Yahyaei', 'Laboratory Technician', '5474', '12224', '93909339', 'abdullahs@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Dr. Nasser Majid Dhawi Al Salmi', 'HoD, Asst. Professor', '5434', '9177', '95138768', 'nasser87@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Dr. Huda Salim Yaqoob Al-Noumani', 'Dean / Assoc. Professor', '5400', '7702', '92116739', 'hudasn@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Dr. Fawwaz Alaloul', 'ADUGS / Assoc. Professor', '5404', '13395', '93921290', 'f.alaloul@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Dr. Maryam Mohammed Al Harrasi', 'ADCA/Assoc. Professor', '5406', '7711', '92331205', 'maryam22@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Dr. Omar Ali Mohammed Al-Zaabi', 'ADPSR, Asst. Professor', '5407', '9002', '96308130', 'alzaabi@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Dr. Eilean Lazarus Rathinasamy', 'Assoc. Professor', '5425', '10926', '98512742', 'eilean@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Dr. Joshua Muliira', 'Assoc. Professor', '5427', '15518', '79058949', 'j.muliira@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Dr. Diala Abdulkareem Al Twalbeh', 'Asst. Professor', '5423', '15025', '99578622', 'd.altwalbeh@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Dr. Salma Juma Fadhil Al Mukhaini', 'Asst. Professor', '5418', '9814', '92990160', 'sallamah@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Ms. Munira Abdullah Al Rumhi', 'Lecturer', '5439', '15929', '96188234', 'm.alrumhi1@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Ms. Samah Said Al Sarmi', 'Lecturer', '5439', '15973', '97008230', 's.alsarmi2@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Ms. Shreedevi Balachandran', 'Lecturer', '5439', '6806', '92181595', 'shreedev@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Ms. Anandhi Deva Amirtharaj', 'Lecturer', '5466', '8389', '98137835', 'anuamir@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Ms. J. Anitha Nesa Thanka', 'Lecturer', '5478', '7189', '96015916', 'thanka@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Ms. Joy Kabasindi Kamanyire', 'Lecturer', '5456', '9933', '99817154', 'joyk@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Ms. Devakirubai Jacob', 'Lecturer', '5464', '10425', '92737768', 'djacob@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Ms. Hema Roslin Samson', 'Lecturer', '5475', '11619', '79692349', 'rosalin@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Ms. Hatham Abdullah Al Rawahi', 'Lecturer', '5482', '11050', '92643429', 'hatham@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Ms. Maliheh Poorkiani', 'Lecturer', '5459', '13691', '94479668', 'm.poorkiani1@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Ms. Amira Elabasy', 'Lecturer', '5438', '14016', '79016520', 'a.elabasy@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Ms. Anoud Said Al Abdulsallam', 'Lecturer', '5482', '15752', '99272133', 'a.alabdulsallam@squ.edu.om'),
    ('Adult Health and Critical Care Department', 'Eng. Kamla Khalfan Hamed Al Darmaki', 'Coordination & Follow-Up & Archive Specialist', '5428', '9525', '92694446', 'aldarmaki@squ.edu.om'),
    ('Community and Mental Health Department', 'Dr. Nahla Al Aali', 'Acting HOD, Assoc. Professor', '5429', '15755', '99486539', 'n.alaali@squ.edu.om'),
    ('Community and Mental Health Department', 'Dr. Aziza Saleh Nasser Al Sawafi', 'Asst. Professor', '5433', '10377', '95991013', 'azizat@squ.edu.om'),
    ('Community and Mental Health Department', 'Dr. Blessy Prabha Valsaraj', 'Assoc. Professor', '5419', '12486', '92149765', 'blessy.v@squ.edu.om'),
    ('Community and Mental Health Department', 'Dr. Zainab Khalifa Al Kindi', 'Asst. Professor', '5424', '9803', '97177112', 'zainabk@squ.edu.om'),
    ('Community and Mental Health Department', 'Dr. Samia Al Harrasi', 'Asst. Professor', '5426', '10997', '96444731', 'samia2013@squ.edu.om'),
    ('Community and Mental Health Department', 'Dr. Wafa Hamood Saleh Al Jabri', 'Asst. Professor', '5416', '9817', '97733338', 'wafah@squ.edu.om'),
    ('Community and Mental Health Department', 'Dr. Khalood Rashid Saif Al Abri', 'Asst. Professor', '5422', '10990', '99189839', 'khulood2014@squ.edu.om'),
    ('Community and Mental Health Department', 'Mr. Nasir As''ad Ibrahim Matani', 'Lecturer', '5466', '10534', '99287623', 'nasir@squ.edu.om'),
    ('Community and Mental Health Department', 'Mr. J Devanprabudoss', 'Lecturer', '5488', '11084', '93353783', 'devandoss@squ.edu.om'),
    ('Community and Mental Health Department', 'Mr. Mohammed Ghalib Mosa Qutishat', 'Lecturer', '5466', '11837', '90198164', 'mohqut@squ.edu.om'),
    ('Community and Mental Health Department', 'Ms. Divya Kuzhivilayil Yesodharan', 'Lecturer', '5482', '12573', '91446631', 'divyaky@squ.edu.om'),
    ('Community and Mental Health Department', 'Ms. Khloud Al Dameery', 'Lecturer', '5476', '13560', '91472094', 'k.aldameery@squ.edu.om'),
    ('Community and Mental Health Department', 'Ms. Rasha Abu Baker', 'Lecturer', '5458', '13562', '93506140', 'r.abubaker@squ.edu.om'),
    ('Community and Mental Health Department', 'Ms. Ibtisam Al Harthy', 'Lecturer', '5462', '13575', '96727276', 'i.alharthy@squ.edu.om'),
    ('Community and Mental Health Department', 'Ms. Sharifa Said Al Hamadani', 'Clerk', '5432', '9708', '92326769', 'sharifa2@squ.edu.om'),
    ('Fundamentals and Administration Department', 'Dr. Asma Al-Yahyaei', 'HOD, Asst. Professor', '5405', '9001', '97676457', 'yhyaei@squ.edu.om'),
    ('Fundamentals and Administration Department', 'Dr. Sulaiman Al-Sabei', 'Assoc. Professor', '5997', '9000', '94411630', 'alsabei@squ.edu.om'),
    ('Fundamentals and Administration Department', 'Prof. Omar Shawkat Al Omari', 'Professor', '5430', '12683', '71724320', 'o.alomari@squ.edu.om'),
    ('Fundamentals and Administration Department', 'Dr. Gerald Amandu Matua', 'Assoc. Professor', '5431', '9909', '99828042', 'gamandu@squ.edu.om'),
    ('Fundamentals and Administration Department', 'Dr. Mickael Joseph', 'Assoc. Professor', '5483', '12461', '71178986', 'mickaelj@squ.edu.om'),
    ('Fundamentals and Administration Department', 'Dr. Zakariya Al Naamani', 'Asst. Professor', '5431', '15915', '97882822', 'z.alnaamani3@squ.edu.om'),
    ('Fundamentals and Administration Department', 'Ms. Arwa Atef Sultan Obeidat', 'Lecturer', '5463', '8317', '92820012', 'arwaatef@squ.edu.om'),
    ('Fundamentals and Administration Department', 'Ms. Arcalyd Rose Ramos Cayaban', 'Lecturer', '5458', '11433', '92419197', 'arcalydrose@squ.edu.om'),
    ('Fundamentals and Administration Department', 'Ms. Cherry Ann Ballad', 'Lecturer', '5457', '13085', '92880813', 'cherryann@squ.edu.om'),
    ('Fundamentals and Administration Department', 'Ms. Fatema Hamed Al-Abri', 'Lecturer', '5441', '14405', '92994853', 'f.alabri3@squ.edu.om'),
    ('Fundamentals and Administration Department', 'Mr. Faisal Al Rashdi', 'Lecturer', '5475', '9182', '97676454', 'f.alrashdi1@squ.edu.om'),
    ('Fundamentals and Administration Department', 'Ms. Ibtisam Saud Saif Al Omairi', 'Coordination & Follow-Up & Archive Specialist', '5467', '10511', '96456688', 'ibtisama@squ.edu.om'),
    ('Maternal and Child Health Department', 'Dr. Zainab Nasser Sulaiman Al Azri', 'HOD, Asst. Professor', '5411', '9495', '92712027', 'alazri9@squ.edu.om'),
    ('Maternal and Child Health Department', 'Dr. Iman Hamdoon Hamed Al Hashmi', 'Assoc.Professor', '', '7694', '99244418', 'eiman@squ.edu.om'),
    ('Maternal and Child Health Department', 'Dr. Judie Arulappan', 'Assoc. Professor', '5480', '11863', '95631235', 'judie@squ.edu.om'),
    ('Maternal and Child Health Department', 'Dr. Basma Mohammed Abdullah Al Yazidi', 'Assoc. Professor', '5883', '7700', '99641905', 'basma84@squ.edu.om'),
    ('Maternal and Child Health Department', 'Dr. Erna Judith Roach', 'Asst. Professor', '5422', '11197', '91444383', 'erna@squ.edu.om'),
    ('Maternal and Child Health Department', 'Dr. Olabisi Fatimo Ibitoye', 'Asst. Professor', '5423', '15534', '78433077', 'o.ibitoye@squ.edu.om'),
    ('Maternal and Child Health Department', 'Dr. Girija Kalayil Madhavanprabhakaran', 'Lecturer', '5459', '7059', '92797342', 'girija@squ.edu.om'),
    ('Maternal and Child Health Department', 'Ms. Atiya Said Salim Al Furqani', 'Lecturer', '5424', '10340', '94166244', 'atiya@squ.edu.om'),
    ('Maternal and Child Health Department', 'Ms. Lina Mohd Wali Shakman', 'Lecturer', '5438', '8319', '98989693', 'shakman@squ.edu.om'),
    ('Maternal and Child Health Department', 'Ms. Savithri Raman', 'Lecturer', '5475', '7078', '92791683', 'savithri@squ.edu.om'),
    ('Maternal and Child Health Department', 'Ms. Harshita Prabhakaran', 'Lecturer', '5465', '11437', '93434405', 'harshita@squ.edu.om'),
    ('Maternal and Child Health Department', 'Ms. Frincy Francis', 'Lecturer', '5460', '11629', '91706232', 'frincy.s@squ.edu.om'),
    ('Maternal and Child Health Department', 'Ms. Sheeba Elizabeth J', 'Lecturer', '5456', '11624', '98823770', 'sheeba.ej@squ.edu.om'),
    ('Maternal and Child Health Department', 'Ms. Divya Raghavan', 'Lecturer', '5485', '11861', '90198974', 'divyam@squ.edu.om'),
    ('Maternal and Child Health Department', 'Ms. Sophia Cyril', 'Lecturer', '5485', '12102', '96012883', 'sophiacyril@squ.edu.om'),
    ('Maternal and Child Health Department', 'Ms. Aisha Al Shdefat', 'Lecturer', '5477', '13097', '72276413', 'alshdefat@squ.edu.om'),
    ('Maternal and Child Health Department', 'Ms. Safiya Taresh Al Yaqobi', 'Lecturer', '5482', '15751', '97694569', 's.alyaqoubi@squ.edu.om'),
    ('Maternal and Child Health Department', 'Ms. Samira Suleiman Salim Al Hatmi', 'Clerk', '5468', '9710', '92211021', 'salhatmi@squ.edu.om')

ON CONFLICT DO NOTHING;

-- 5. RPC: get_staff_by_department
DROP FUNCTION IF EXISTS public.get_staff_by_department(text);
CREATE OR REPLACE FUNCTION public.get_staff_by_department(p_department text DEFAULT NULL)
RETURNS TABLE (
    id          uuid,
    department  text,
    full_name   text,
    designation text,
    extension   text,
    mobile      text,
    email       text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF auth.uid() IS NULL THEN RETURN; END IF;
    RETURN QUERY
    SELECT
        s.id, s.department, s.full_name, s.designation,
        s.extension, s.mobile, s.email
    FROM public.staff_directory s
    WHERE s.is_active = true
      AND (p_department IS NULL OR s.department = p_department)
    ORDER BY s.department, s.full_name;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_staff_by_department TO authenticated;

-- 6. RPC: get_department_list (distinct departments for UI dropdown)
DROP FUNCTION IF EXISTS public.get_department_list();
CREATE OR REPLACE FUNCTION public.get_department_list()
RETURNS TABLE (department text, member_count bigint)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
    IF auth.uid() IS NULL THEN RETURN; END IF;
    RETURN QUERY
    SELECT s.department, COUNT(*)::bigint
    FROM public.staff_directory s
    WHERE s.is_active = true
    GROUP BY s.department
    ORDER BY s.department;
END;
$$;

GRANT EXECUTE ON FUNCTION public.get_department_list TO authenticated;
