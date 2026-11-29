import os
import sys
from reportlab.lib.pagesizes import letter, A4
from reportlab.lib import colors
from reportlab.platypus import (
    SimpleDocTemplate, Paragraph, Spacer, Table, TableStyle, PageBreak, KeepTogether, HRFlowable
)
from reportlab.lib.styles import getSampleStyleSheet, ParagraphStyle
from reportlab.lib.enums import TA_CENTER, TA_JUSTIFY, TA_LEFT, TA_RIGHT
from reportlab.pdfgen import canvas

class NumberedCanvas(canvas.Canvas):
    def __init__(self, *args, **kwargs):
        super(NumberedCanvas, self).__init__(*args, **kwargs)
        self._saved_page_states = []

    def showPage(self):
        self._saved_page_states.append(dict(self.__dict__))
        self._startPage()

    def save(self):
        num_pages = len(self._saved_page_states)
        for state in self._saved_page_states:
            self.__dict__.update(state)
            self.draw_page_decorations(num_pages)
            super(NumberedCanvas, self).showPage()
        super(NumberedCanvas, self).save()

    def draw_page_decorations(self, page_count):
        self.saveState()
        # Cover page (page 1) should not have the running header/footer
        if self._pageNumber > 1:
            # Header
            self.setFont("Helvetica-Bold", 8)
            self.setFillColor(colors.HexColor("#6B1D2F")) # maroon accent
            self.drawString(40, 810, "GL BAJAJ")
            self.setFont("Helvetica", 7)
            self.setFillColor(colors.HexColor("#333333"))
            self.drawString(95, 810, "Institute of Technology & Management, Greater Noida")
            
            self.drawRightString(555, 815, "[Approved by AICTE, GOVT. of India & Affiliated to")
            self.drawRightString(555, 805, "Dr. APJ Abdul Kalam Technical University, Lucknow, U.P. India]")
            
            self.setStrokeColor(colors.HexColor("#B0BEC5"))
            self.setLineWidth(0.6)
            self.line(40, 798, 555, 798)

            # Footer
            self.setStrokeColor(colors.HexColor("#CFD8DC"))
            self.setLineWidth(0.5)
            self.line(40, 38, 555, 38)
            
            self.setFont("Helvetica-Oblique", 7.5)
            self.setFillColor(colors.HexColor("#546E7A"))
            self.drawString(40, 26, "VetCare Pro: IoT Pet Health Monitoring System (BMC-353)")
            self.drawRightString(555, 26, f"Page {self._pageNumber} of {page_count}")
        self.restoreState()

def build_pdf(filename):
    doc = SimpleDocTemplate(
        filename,
        pagesize=A4,
        leftMargin=40,
        rightMargin=40,
        topMargin=50,
        bottomMargin=50
    )

    styles = getSampleStyleSheet()

    # Custom styles
    c_primary = colors.HexColor("#1A365D")   # Deep navy
    c_accent = colors.HexColor("#2B6CB0")    # Slate blue
    c_dark = colors.HexColor("#2D3748")      # Text body
    c_light = colors.HexColor("#F7FAFC")     # Table alternate

    title_inst = ParagraphStyle(
        'InstTitle',
        parent=styles['Normal'],
        fontName='Helvetica-Bold',
        fontSize=15,
        leading=18,
        alignment=TA_CENTER,
        textColor=colors.HexColor("#6B1D2F")
    )
    
    sub_inst = ParagraphStyle(
        'InstSub',
        parent=styles['Normal'],
        fontName='Helvetica',
        fontSize=8.5,
        leading=11,
        alignment=TA_CENTER,
        textColor=colors.HexColor("#4A5568")
    )

    synopsis_title = ParagraphStyle(
        'SynopsisTitle',
        parent=styles['Normal'],
        fontName='Helvetica-Bold',
        fontSize=13,
        leading=17,
        alignment=TA_CENTER,
        textColor=c_primary
    )

    proj_title = ParagraphStyle(
        'ProjectTitle',
        parent=styles['Normal'],
        fontName='Helvetica-Bold',
        fontSize=13,
        leading=17,
        alignment=TA_CENTER,
        textColor=colors.HexColor("#0D3B66")
    )

    sec_heading = ParagraphStyle(
        'SecHeading',
        parent=styles['Normal'],
        fontName='Helvetica-Bold',
        fontSize=11.5,
        leading=15,
        textColor=c_primary,
        spaceBefore=8,
        spaceAfter=4
    )

    subsec_heading = ParagraphStyle(
        'SubSecHeading',
        parent=styles['Normal'],
        fontName='Helvetica-Bold',
        fontSize=10,
        leading=13,
        textColor=c_accent,
        spaceBefore=6,
        spaceAfter=3
    )

    body_style = ParagraphStyle(
        'BodyDark',
        parent=styles['Normal'],
        fontName='Helvetica',
        fontSize=9,
        leading=13,
        alignment=TA_JUSTIFY,
        textColor=c_dark,
        spaceBefore=2,
        spaceAfter=4
    )

    bullet_style = ParagraphStyle(
        'BulletText',
        parent=styles['Normal'],
        fontName='Helvetica',
        fontSize=8.8,
        leading=12.5,
        alignment=TA_LEFT,
        textColor=c_dark,
        leftIndent=15,
        firstLineIndent=-10,
        spaceBefore=1,
        spaceAfter=2
    )

    table_header = ParagraphStyle(
        'TableHeader',
        parent=styles['Normal'],
        fontName='Helvetica-Bold',
        fontSize=8.5,
        leading=11,
        alignment=TA_CENTER,
        textColor=colors.white
    )

    table_cell = ParagraphStyle(
        'TableCell',
        parent=styles['Normal'],
        fontName='Helvetica',
        fontSize=8,
        leading=10.5,
        alignment=TA_LEFT,
        textColor=c_dark
    )

    table_cell_center = ParagraphStyle(
        'TableCellCenter',
        parent=styles['Normal'],
        fontName='Helvetica',
        fontSize=8,
        leading=10.5,
        alignment=TA_CENTER,
        textColor=c_dark
    )

    story = []

    # =========================================================================
    # PAGE 1: COVER PAGE
    # =========================================================================
    story.append(Spacer(1, 10))
    story.append(Paragraph("GL BAJAJ", title_inst))
    story.append(Paragraph("Institute of Technology & Management<br/><b>FIND YOUR SPARK</b>", ParagraphStyle('InstSub2', parent=sub_inst, fontSize=9.5, leading=12)))
    story.append(Spacer(1, 4))
    story.append(Paragraph("[Approved by AICTE, GOVT. of India & Affiliated to Dr. APJ Abdul Kalam Technical University, Lucknow, U.P. India]", sub_inst))
    story.append(Spacer(1, 35))

    story.append(Paragraph("MINI PROJECT SYNOPSIS", synopsis_title))
    story.append(Paragraph("On", ParagraphStyle('On', parent=synopsis_title, fontSize=11, fontName='Helvetica', spaceBefore=4, spaceAfter=4)))
    story.append(Spacer(1, 6))

    story.append(Paragraph("VETCARE PRO: IOT-BASED REAL-TIME PET HEALTH MONITORING<br/>AND TELEMETRY SYSTEM USING BLE AND MQTT", proj_title))
    story.append(Spacer(1, 6))
    story.append(Paragraph("<b>(BMC-353)</b>", ParagraphStyle('CourseCode', parent=synopsis_title, fontSize=11.5)))
    story.append(Spacer(1, 14))

    story.append(Paragraph("Department of Master of Computer Applications", ParagraphStyle('Dept', parent=synopsis_title, fontName='Helvetica', fontSize=11, textColor=colors.HexColor("#2D3748"))))
    story.append(Spacer(1, 40))

    # Center Emblem simulation box
    emblem_data = [
        [Paragraph("<font size=16 color='#D4AF37'>★ ★ ★ ★ ★</font><br/><b><font size=14 color='#1A365D'>GL BAJAJ</font></b><br/><font size=8 color='#555555'>Greater Noida • Established 2005</font>", ParagraphStyle('Emb', parent=styles['Normal'], alignment=TA_CENTER, leading=16))]
    ]
    emblem_table = Table(emblem_data, colWidths=[240])
    emblem_table.setStyle(TableStyle([
        ('ALIGN', (0,0), (-1,-1), 'CENTER'),
        ('VALIGN', (0,0), (-1,-1), 'MIDDLE'),
        ('BOX', (0,0), (-1,-1), 1.5, colors.HexColor("#D4AF37")),
        ('BACKGROUND', (0,0), (-1,-1), colors.HexColor("#FFFDF5")),
        ('TOPPADDING', (0,0), (-1,-1), 14),
        ('BOTTOMPADDING', (0,0), (-1,-1), 14),
    ]))
    story.append(emblem_table)

    story.append(Spacer(1, 45))
    story.append(Paragraph("<b>(SESSION 2026-27)</b>", ParagraphStyle('Sess', parent=synopsis_title, fontSize=10)))
    story.append(Spacer(1, 10))
    story.append(Paragraph("<b>G.L. Bajaj Institute of Technology & Management,<br/>Greater Noida</b>", ParagraphStyle('Coll', parent=synopsis_title, fontSize=11.5, leading=15)))
    story.append(Spacer(1, 45))

    sub_table_data = [
        [
            Paragraph("<b>Under the Guidance of:</b><br/><br/><b>[Mentor / Guide Name]</b><br/>Assistant Professor<br/>Department of MCA", ParagraphStyle('Guid', parent=styles['Normal'], fontName='Helvetica', fontSize=9, leading=13)),
            Paragraph("<b>Submitted by:</b><br/><br/><b>[Student Name]</b><br/>Roll No: [Your University Roll No.]<br/>MCA 3rd Semester", ParagraphStyle('Subm', parent=styles['Normal'], fontName='Helvetica', fontSize=9, leading=13, alignment=TA_RIGHT))
        ]
    ]
    sub_table = Table(sub_table_data, colWidths=[250, 260])
    sub_table.setStyle(TableStyle([
        ('VALIGN', (0,0), (-1,-1), 'TOP'),
        ('LEFTPADDING', (0,0), (-1,-1), 0),
        ('RIGHTPADDING', (0,0), (-1,-1), 0),
    ]))
    story.append(sub_table)

    story.append(PageBreak())

    # =========================================================================
    # PAGE 2: PROFORMA FOR APPROVAL
    # =========================================================================
    proforma_head = [
        [Paragraph("<b>Mentor Name:</b> ___________________________", ParagraphStyle('M1', parent=body_style, fontSize=8.5)),
         Paragraph("<b>Student Name:</b> ___________________________<br/><b>Roll No.:</b> ___________________________", ParagraphStyle('M2', parent=body_style, fontSize=8.5, alignment=TA_RIGHT))]
    ]
    t_prof_head = Table(proforma_head, colWidths=[255, 255])
    t_prof_head.setStyle(TableStyle([('VALIGN', (0,0), (-1,-1), 'TOP')]))
    story.append(t_prof_head)
    story.append(Spacer(1, 14))

    story.append(Paragraph("PROFORMA FOR APPROVAL OF MCA MINI PROJECT (BMC-353)", ParagraphStyle('ProfTitle', parent=synopsis_title, fontSize=11, spaceAfter=14)))

    form_rows = [
        ("1. Roll No.", "…………………………………………………………………………."),
        ("2. Name of the student", "-----------------------------------------------------------------------------------"),
        ("3. E-mail", "-----------------------------------------------------------------------------------"),
        ("4. Mob. No.", "-----------------------------------------------------------------------------------"),
        ("5. Title of the Mini Project", "<b>VetCare Pro: IoT-Based Real-Time Pet Health Monitoring and Telemetry System Using BLE and MQTT</b>"),
        ("6. Name of the Mentor", "-----------------------------------------------------------------------------------")
    ]
    f_data = []
    for label, val in form_rows:
        f_data.append([
            Paragraph(f"<b>{label}</b>", ParagraphStyle('FL', parent=body_style, fontSize=9)),
            Paragraph(val, ParagraphStyle('FV', parent=body_style, fontSize=9))
        ])
    t_form = Table(f_data, colWidths=[150, 360])
    t_form.setStyle(TableStyle([
        ('VALIGN', (0,0), (-1,-1), 'MIDDLE'),
        ('BOTTOMPADDING', (0,0), (-1,-1), 8),
        ('TOPPADDING', (0,0), (-1,-1), 4),
    ]))
    story.append(t_form)
    story.append(Spacer(1, 14))
    story.append(HRFlowable(width="100%", thickness=1, color=colors.HexColor("#718096"), spaceBefore=5, spaceAfter=12))

    story.append(Paragraph("<b>For Mentors Use Only:</b>", ParagraphStyle('FMO', parent=body_style, fontName='Helvetica-Bold', fontSize=9.5)))
    story.append(Spacer(1, 8))

    eval_data = [
        [
            Paragraph("<font size=10><b>[  ] Approved</b></font>", ParagraphStyle('App', parent=body_style, alignment=TA_CENTER)),
            Paragraph("<font size=10><b>[  ] Not Approved</b></font>", ParagraphStyle('NotApp', parent=body_style, alignment=TA_CENTER)),
            Paragraph("<b>Signature of Mentor:</b> ____________________<br/><br/><b>Date:</b> ____________________", ParagraphStyle('Sig', parent=body_style, fontSize=9, alignment=TA_RIGHT))
        ]
    ]
    t_eval = Table(eval_data, colWidths=[130, 140, 240])
    t_eval.setStyle(TableStyle([
        ('BOX', (0,0), (0,0), 1, colors.HexColor("#A0AEC0")),
        ('BOX', (1,0), (1,0), 1, colors.HexColor("#A0AEC0")),
        ('BACKGROUND', (0,0), (0,0), colors.HexColor("#F7FAFC")),
        ('BACKGROUND', (1,0), (1,0), colors.HexColor("#F7FAFC")),
        ('VALIGN', (0,0), (-1,-1), 'MIDDLE'),
        ('TOPPADDING', (0,0), (1,0), 10),
        ('BOTTOMPADDING', (0,0), (1,0), 10),
    ]))
    story.append(t_eval)
    story.append(Spacer(1, 16))

    sugg_content = [
        [Paragraph("<b>Suggestions (if any) :-</b><br/><br/>" +
                   "1. ____________________________________________________________________________<br/><br/>" +
                   "2. ____________________________________________________________________________<br/><br/>" +
                   "3. ____________________________________________________________________________<br/><br/>" +
                   "4. ____________________________________________________________________________<br/><br/>" +
                   "5. ____________________________________________________________________________",
                   ParagraphStyle('Sugg', parent=body_style, fontSize=8.8, leading=14))]
    ]
    t_sugg = Table(sugg_content, colWidths=[510])
    t_sugg.setStyle(TableStyle([
        ('BOX', (0,0), (-1,-1), 1, colors.HexColor("#CBD5E0")),
        ('TOPPADDING', (0,0), (-1,-1), 10),
        ('BOTTOMPADDING', (0,0), (-1,-1), 16),
        ('LEFTPADDING', (0,0), (-1,-1), 12),
        ('RIGHTPADDING', (0,0), (-1,-1), 12),
        ('BACKGROUND', (0,0), (-1,-1), colors.HexColor("#FAFAFA"))
    ]))
    story.append(t_sugg)

    story.append(PageBreak())

    # =========================================================================
    # PAGE 3: 1. ABSTRACT
    # =========================================================================
    story.append(Paragraph("1. Abstract -", sec_heading))
    story.append(Paragraph(
        "Continuous physiological and behavioral monitoring of domestic pets and hospitalized veterinary patients is paramount for the early detection of life-threatening clinical emergencies, post-operative trauma, and degenerative conditions. Unlike human healthcare, animals are incapable of articulating internal pain or physiological distress, often leaving pet owners and veterinary clinicians unaware of clinical deterioration until severe symptoms manifest. Conventional veterinary practices rely almost entirely on sporadic physical hospital visits and manual paper-based logs. Such episodic assessments fail to capture transient anomalies (e.g., sudden arrhythmia or acute hypoxia) and cause 'white-coat' stress in pets, which distorts baseline clinical readings.",
        body_style
    ))
    story.append(Paragraph(
        "To resolve these limitations, the proposed <b>VetCare Pro: IoT-Based Real-Time Pet Health Monitoring and Telemetry System Using BLE and MQTT</b> is developed as an integrated, non-invasive wearable telemetry system. Built around a high-performance, energy-efficient <b>ESP32 microcontroller</b> integrated into a comfortable animal collar, the system interfaces biometric sensors to continuously acquire <b>Heart Rate (BPM)</b>, <b>Blood Oxygen Saturation (SpO2)</b>, <b>Body Temperature (°F)</b>, <b>Activity / Step Counts</b>, <b>Spatial Orientation (Pitch and Roll)</b>, and <b>Collar Battery Voltage</b>.",
        body_style
    ))
    story.append(Paragraph(
        "The system incorporates a robust tripartite communications framework: (1) short-range, low-latency telemetry over <b>Bluetooth Low Energy (BLE)</b> via custom GATT services; (2) long-range cloud-synchronized streaming via the lightweight <b>MQTT protocol</b> using an active IoT broker (<code>broker.emqx.io</code>), enabling remote veterinary supervision; and (3) fail-safe edge logging via an onboard <b>SD card storage engine (<code>health_log.csv</code>)</b> that guarantees zero data loss during network blackouts. A high-performance companion mobile app engineered with <b>Flutter</b> and <b>GetX</b> state management provides real-time visual dashboards, threshold-based alerts, and interactive historical tabular reports.",
        body_style
    ))
    story.append(Paragraph(
        "The proposed system drastically reduces manual care burden, prevents clinic-induced distress, provides continuous vital sign surveillance, and establishes a secure, centralized digital repository of longitudinal animal telemetry.",
        body_style
    ))
    story.append(PageBreak())

    # =========================================================================
    # PAGE 4: 2. INTRODUCTION
    # =========================================================================
    story.append(Paragraph("2. Introduction -", sec_heading))
    story.append(Paragraph("2.1 Background", subsec_heading))
    story.append(Paragraph(
        "Domestic pets—primarily dogs and cats—have become integral members of modern households. Like humans, domestic animals are highly susceptible to cardiovascular failures, respiratory illnesses, heatstroke, and physical trauma. Continuous surveillance of vital signs is clinically critical during post-surgical convalescence, intensive care monitoring, and management of chronic geriatric conditions.",
        body_style
    ))
    story.append(Paragraph(
        "Recent revolutions in the Internet of Things (IoT), edge microcomputing, and wireless communication standards have established new paradigms for wearable biomedical instrumentation. Wearable biosensors embedded in pet collars facilitate non-invasive data gathering without impeding the animal's natural gait and behavior. Combining localized BLE connectivity with globally routed MQTT telemetry enables comprehensive home-based and remote clinical monitoring.",
        body_style
    ))

    story.append(Paragraph("2.2 Problem Statement", subsec_heading))
    story.append(Paragraph(
        "The conventional diagnostic and monitoring ecosystem in veterinary medicine suffers from several acute vulnerabilities:",
        body_style
    ))
    p_statements = [
        "Animals cannot communicate internal symptoms verbally, leading to delayed medical intervention.",
        "Clinical veterinary checkups induce acute animal stress ('white-coat syndrome'), causing artificial vital spikes.",
        "Episodic physical evaluations completely miss nocturnal, intermittent, and transient physiological irregularities.",
        "Manual record keeping on paper charts or disjointed spreadsheets is error-prone, fragmented, and tedious.",
        "Existing clinical telemetry monitors are bulky, mains-powered, prohibitively expensive, and immobilize the animal.",
        "Current commercial pet trackers focus solely on basic step-counts or GPS location, failing to monitor biomedical vitals (Heart Rate, SpO2, and Body Temperature).",
        "Absence of dual-channel failover: commercial collars fail when disconnected from home Wi-Fi or cellular networks, resulting in total data loss."
    ]
    for ps in p_statements:
        story.append(Paragraph(f"&bull; {ps}", bullet_style))

    story.append(PageBreak())

    # =========================================================================
    # PAGE 5: 2.3 NEED & 3. OBJECTIVES & SCOPE
    # =========================================================================
    story.append(Paragraph("2.3 Need of the System", subsec_heading))
    story.append(Paragraph("The proposed VetCare Pro system is needed to:", body_style))
    needs = [
        "Automate continuous and non-invasive pet vital sign surveillance in real time.",
        "Enable early detection of life-threatening cardiovascular and respiratory emergencies.",
        "Eliminate clinical stress by enabling pets to be evaluated in their familiar domestic environments.",
        "Provide dual-telemetry redundancy (instant local BLE for owners + cloud MQTT for veterinarians).",
        "Ensure uninterrupted offline persistence via SD-card CSV storage during network dead zones.",
        "Track activity steps and spatial posture (Pitch/Roll) to contextualize cardiovascular fluctuations against physical exertion.",
        "Generate centralized, exportable digital logs for evidence-based veterinary diagnoses."
    ]
    for n in needs:
        story.append(Paragraph(f"&bull; {n}", bullet_style))

    story.append(Paragraph("3. Objectives -", sec_heading))
    story.append(Paragraph("3.1 Objectives", subsec_heading))
    story.append(Paragraph("The core engineering and clinical objectives of the proposed project are:", body_style))
    objs = [
        "Design and construct an ultra-compact, lightweight wearable collar IoT node based on the ESP32 microcontroller.",
        "Interface and calibrate non-invasive sensors for Heart Rate (BPM), Blood Oxygen (SpO2), Temperature (°F), and 3-axis motion.",
        "Implement short-range Bluetooth Low Energy (BLE) GATT streaming with dynamic MTU negotiation for fast local transfer.",
        "Deploy a cloud-connected MQTT publish-subscribe client over broker.emqx.io for remote veterinary telemetry access.",
        "Engineer an edge SD-card CSV logging engine to store un-synced data frames during Wi-Fi or Bluetooth disconnections.",
        "Develop an interactive, cross-platform Flutter mobile application utilizing GetX reactive state management.",
        "Implement automatic threshold-based anomaly detection alerting owners to critical physiological spikes.",
        "Incorporate an offline CSV ingestion engine to parse, deduplicate, and display stored SD-card health records in a clean tabular view.",
        "Evaluate prototype power efficiency, transmission latency, and sensor reliability under real-world movement."
    ]
    for o in objs:
        story.append(Paragraph(f"&bull; {o}", bullet_style))

    story.append(Paragraph("3.2 Scope", subsec_heading))
    story.append(Paragraph(
        "The system encompasses domestic canines and felines in private residences, veterinary recovery wards, animal rescue shelters, and training facilities. It caters to Pet Owners, Veterinary Clinicians, and Shelter Wardens. The initial prototype focuses on physical vital acquisition, hybrid BLE/MQTT communication, offline SD logging, and Flutter dashboard visualization.",
        body_style
    ))

    story.append(PageBreak())

    # =========================================================================
    # PAGE 6: 4. LITERATURE SURVEY
    # =========================================================================
    story.append(Paragraph("4. Literature Survey -", sec_heading))
    story.append(Spacer(1, 4))

    lit_data = [
        [
            Paragraph("<b>Author / Year</b>", table_header),
            Paragraph("<b>Existing System</b>", table_header),
            Paragraph("<b>Technology</b>", table_header),
            Paragraph("<b>Limitation</b>", table_header)
        ],
        [
            Paragraph("Baker et al.<br/>(2017)", table_cell_center),
            Paragraph("Remote animal monitoring with RFID & GSM alerts", table_cell),
            Paragraph("RFID, GSM SIM Module, 8-bit MCU", table_cell),
            Paragraph("High operational SMS charges; lacks continuous high-throughput vital streaming; severe battery drain.", table_cell)
        ],
        [
            Paragraph("Kumar & Sahu<br/>(2020)", table_cell_center),
            Paragraph("IoT livestock vital tracking via cloud server", table_cell),
            Paragraph("Arduino Uno, ESP8266 Wi-Fi, ThingSpeak", table_cell),
            Paragraph("Heavy, rigid form factor; strictly reliant on continuous Wi-Fi; lacks offline edge storage and BLE mode.", table_cell)
        ],
        [
            Paragraph("Brugarolas et al.<br/>(2018)", table_cell_center),
            Paragraph("Wearable physiological sensor harness for dogs", table_cell),
            Paragraph("ECG sensor vest, Bluetooth Classic", table_cell),
            Paragraph("Bulky vest restricts animal mobility; short battery lifespan; confined to local Bluetooth without cloud telemetry.", table_cell)
        ],
        [
            Paragraph("Al-Zubaidi et al.<br/>(2021)", table_cell_center),
            Paragraph("Livestock health tracking using LoRaWAN", table_cell),
            Paragraph("LoRaWAN Transceiver, IoT Gateway", table_cell),
            Paragraph("Low data bandwidth prevents streaming high-frequency biometric PPG and orientation waveforms in real time.", table_cell)
        ],
        [
            Paragraph("<b>Proposed System<br/>(VetCare Pro)</b>", table_cell_center),
            Paragraph("<b>Hybrid BLE & MQTT Pet Telemetry with Offline SD Logging</b>", table_cell),
            Paragraph("<b>ESP32, MAX30102, IMU, BLE, MQTT, Flutter & GetX</b>", table_cell),
            Paragraph("<b>Prototype battery longevity requires optimized sleep cycles; optical biosensor accuracy depends on fur contact.</b>", table_cell)
        ]
    ]

    t_lit = Table(lit_data, colWidths=[80, 140, 130, 160])
    t_lit.setStyle(TableStyle([
        ('BACKGROUND', (0,0), (-1,0), c_primary),
        ('ALIGN', (0,0), (-1,0), 'CENTER'),
        ('VALIGN', (0,0), (-1,-1), 'MIDDLE'),
        ('GRID', (0,0), (-1,-1), 0.5, colors.HexColor("#CBD5E0")),
        ('ROWBACKGROUNDS', (0,1), (-1,-2), [colors.white, c_light]),
        ('BACKGROUND', (0,-1), (-1,-1), colors.HexColor("#EBF8FF")),
        ('TOPPADDING', (0,0), (-1,-1), 6),
        ('BOTTOMPADDING', (0,0), (-1,-1), 6),
    ]))
    story.append(t_lit)
    story.append(PageBreak())

    # =========================================================================
    # PAGE 7: RESEARCH GAP
    # =========================================================================
    story.append(Paragraph("Research Gap: -", sec_heading))
    story.append(Paragraph(
        "Most existing animal telemetry and wearable pet health initiatives suffer from severe design dichotomies: they either operate <b>exclusively on short-range Bluetooth</b>, leaving pet owners uninformed once out of range, or depend <b>entirely on continuous Wi-Fi/GSM cloud infrastructure</b>, which experiences catastrophic data loss whenever pets move into network dead spots or when Wi-Fi is toggled off.",
        body_style
    ))
    story.append(Paragraph(
        "Furthermore, contemporary consumer pet products (e.g., smart collars) prioritize basic GPS geofencing or generic activity counters, completely omitting <b>clinical-grade physiological vitals</b> (Heart Rate, SpO2, and Body Temperature). Conversely, clinical veterinary systems are tethered and prohibitively expensive. There is a marked absence of an integrated, fault-tolerant telemetry system that correlates biomedical vitals with biomechanical posture (Pitch, Roll, Steps) to distinguish genuine physiological distress from playful exertion.",
        body_style
    ))
    story.append(Paragraph(
        "<b>VetCare Pro bridges this research gap by establishing a unified, multi-channel architecture:</b>",
        body_style
    ))
    gaps = [
        "<b>Simultaneous Multi-Vital Fusion:</b> Captures Heart Rate (BPM), SpO2, Body Temp (°F), Activity (Steps), and Posture (Pitch/Roll).",
        "<b>Adaptive Dual-Channel Routing:</b> Seamlessly routes data through cloud MQTT over Wi-Fi when online, and falls back to local BLE GATT streams when offline.",
        "<b>Zero-Loss Edge Persistence:</b> Continuously writes timestamped CSV frames to an onboard SD card during total wireless blackout.",
        "<b>Intelligent Mobile Synchronization:</b> A modern Flutter/GetX interface capable of reading live wireless streams as well as parsing offline SD-card CSV logs with automated de-duplication."
    ]
    for g in gaps:
        story.append(Paragraph(f"&bull; {g}", bullet_style))

    story.append(PageBreak())

    # =========================================================================
    # PAGE 8: 5. EXISTING AND PROPOSED SYSTEM
    # =========================================================================
    story.append(Paragraph("5. Existing and Proposed System -", sec_heading))
    story.append(Paragraph("5.1 Existing System", subsec_heading))
    story.append(Paragraph("In conventional veterinary health monitoring, pet health tracking is conducted via:", body_style))
    story.append(Paragraph("&bull; Infrequent physical examinations at veterinary clinics.", bullet_style))
    story.append(Paragraph("&bull; Paper registers, treatment charts, and handwritten logs.", bullet_style))
    story.append(Paragraph("&bull; Bulky, mains-powered wired clinical monitors confined to operating rooms.", bullet_style))
    story.append(Paragraph("&bull; Manual temperature measurement using invasive rectal thermometers.", bullet_style))

    story.append(Spacer(1, 4))
    story.append(Paragraph("<b>Limitations of Existing System:</b>", subsec_heading))
    elims = [
        "Extreme dependency on manual observation and sporadic veterinary checks.",
        "Vulnerability to 'white-coat' stress artificially skewing vital parameters.",
        "Inability to detect intermittent nocturnal crises (hypoxia, cardiac arrest) in time.",
        "Fragmented, non-standardized paper records leading to diagnostic oversights.",
        "High clinical costs and immobility of conventional monitoring machinery.",
        "Absence of remote telemetry: owners cannot monitor pets while at work.",
        "Complete data loss when internet or Bluetooth disconnects in standard smart collars."
    ]
    for el in elims:
        story.append(Paragraph(f"1. {el}" if elims.index(el)==0 else f"{elims.index(el)+1}. {el}", bullet_style))

    story.append(Spacer(1, 6))
    story.append(Paragraph("5.2 Proposed System", subsec_heading))
    story.append(Paragraph(
        "The proposed <b>VetCare Pro</b> system automates and modernizes pet health management through a smart IoT collar and an intelligent Flutter mobile application.",
        body_style
    ))
    story.append(Paragraph("<b>The end-to-end data pipeline is structured as:</b>", body_style))

    pipe_data = [
        [Paragraph(
            "<font size=8.5 color='#1A365D'><b>Sensor Data Acquisition</b><br/>(Pulse, SpO2, Temp, IMU)</font> → " +
            "<font size=8.5 color='#1A365D'><b>ESP32 Edge Filtering</b><br/>& JSON Packaging</font> → " +
            "<font size=8.5 color='#2B6CB0'><b>Dual Transmission</b><br/>(BLE / MQTT / SD Log)</font> → " +
            "<font size=8.5 color='#2B6CB0'><b>Flutter App Ingestion</b><br/>& GetX Reactive State</font> → " +
            "<font size=8.5 color='#0D3B66'><b>Live Dashboard, Alerts</b><br/>& CSV Analytics</font>",
            ParagraphStyle('Pipe', parent=styles['Normal'], alignment=TA_CENTER, leading=13)
        )]
    ]
    t_pipe = Table(pipe_data, colWidths=[510])
    t_pipe.setStyle(TableStyle([
        ('BOX', (0,0), (-1,-1), 1, colors.HexColor("#2B6CB0")),
        ('BACKGROUND', (0,0), (-1,-1), colors.HexColor("#EDF2F7")),
        ('TOPPADDING', (0,0), (-1,-1), 8),
        ('BOTTOMPADDING', (0,0), (-1,-1), 8),
    ]))
    story.append(t_pipe)

    story.append(Spacer(1, 6))
    story.append(Paragraph("<b>Key Advantages:</b>", subsec_heading))
    advs = [
        "<b>Automated Continuous Telemetry:</b> Uninterrupted monitoring of critical vitals without manual human effort.",
        "<b>Dual-Mode Wireless Connectivity:</b> BLE for ultra-fast local interaction; MQTT for unlimited global remote surveillance.",
        "<b>Zero Data Loss:</b> SD-card edge persistence safely buffers records during complete network disconnections.",
        "<b>Low-Cost & Open Architecture:</b> Built on affordable, readily accessible ESP32 hardware and Flutter open-source stack.",
        "<b>Holistic Health Context:</b> Combines physiological vitals with spatial posture (Pitch/Roll) and physical activity (Steps).",
        "<b>Battery Monitoring:</b> Real-time collar battery potential monitoring prevents sudden monitoring blackout."
    ]
    for adv in advs:
        story.append(Paragraph(f"&bull; {adv}", bullet_style))

    story.append(PageBreak())

    # =========================================================================
    # PAGE 9: 6. METHODOLOGY AND DESIGN
    # =========================================================================
    story.append(Paragraph("6. Methodology and Design -", sec_heading))
    story.append(Paragraph("6.1 Development Methodology", subsec_heading))
    story.append(Paragraph(
        "The project follows an <b>Iterative and Incremental Development Methodology</b> consisting of ten rigorous engineering stages:",
        body_style
    ))
    stages = [
        "<b>Requirement Analysis & Biometric Standardization:</b> Formulating clinical animal normal ranges for BPM, SpO2, and Temp.",
        "<b>Hardware Circuit Prototyping:</b> Interfacing MAX30102, DS18B20/thermistor, MPU6050, and SD Card module with ESP32 via I2C and SPI buses.",
        "<b>Firmware & Edge Signal Processing:</b> Implementing digital noise filtering, moving average computations, and JSON serialization.",
        "<b>Bluetooth Low Energy (BLE) Module Implementation:</b> Creating custom GATT services, TX/RX characteristics, and negotiating 512-byte MTU.",
        "<b>MQTT Cloud Telemetry Integration:</b> Configuring MQTT topics (health/esp32/data, health/esp32/cmd) on broker.emqx.io.",
        "<b>Offline Edge Storage Engine:</b> Configuring SD card file management to append structured CSV records during network loss.",
        "<b>Mobile Application UI/UX Design:</b> Architecting the Flutter Material 3 interface with dynamic cards and GetX state controllers.",
        "<b>Subsystem Integration & Dynamic Switching:</b> Building protocol auto-switching logic: MQTT prioritized when online, fallback to BLE, SD card when offline.",
        "<b>System Validation & Stress Testing:</b> Performing latency analysis, packet-loss testing, and simulated animal movement scenarios.",
        "<b>Deployment, Packaging & Documentation:</b> Compiling release APKs, finalizing schematics, and creating academic documentation."
    ]
    for i, st in enumerate(stages, 1):
        story.append(Paragraph(f"{i}. {st}", bullet_style))

    story.append(Spacer(1, 6))
    story.append(Paragraph("6.2 System Workflow", subsec_heading))
    story.append(Paragraph(
        "The operational lifecycle commences when the ESP32 collar is powered. Biosensors are polled in a periodic loop. Extracted data points are packaged into a structured JSON string containing <code>BPM, SpO2, TempF, Steps, Pitch, Roll, Batt</code>. If Wi-Fi is active, the JSON string is published to the remote MQTT broker. Simultaneously, if a mobile handset is connected via BLE, the payload is transmitted across the BLE GATT characteristic. If all wireless links are down, the telemetry frame is logged to <code>health_log.csv</code> on the onboard SD card. The mobile app decodes the active stream, evaluates thresholds, updates dashboard cards, and logs entries for historical reporting.",
        body_style
    ))

    flow_box_data = [
        [
            Paragraph("<b>ESP32 Initialization</b><br/>(Check I2C, SPI, SD)", table_cell_center),
            Paragraph("→", table_cell_center),
            Paragraph("<b>Sensor Polling</b><br/>(Pulse, Temp, IMU)", table_cell_center),
            Paragraph("→", table_cell_center),
            Paragraph("<b>JSON Packaging</b><br/>(Structured Payload)", table_cell_center),
            Paragraph("→", table_cell_center),
            Paragraph("<b>Route: MQTT / BLE / SD-Card</b>", table_cell_center)
        ],
        [
            Paragraph("<b>Offline CSV Sync</b><br/>(Ingest via SD Card)", table_cell_center),
            Paragraph("←", table_cell_center),
            Paragraph("<b>Historical Logs</b><br/>(Tabular View & Filter)", table_cell_center),
            Paragraph("←", table_cell_center),
            Paragraph("<b>Alert Validation</b><br/>(Check Critical Limits)", table_cell_center),
            Paragraph("←", table_cell_center),
            Paragraph("<b>Flutter App Display</b><br/>(GetX Live Dashboard)", table_cell_center)
        ]
    ]
    t_flow = Table(flow_box_data, colWidths=[100, 15, 100, 15, 110, 15, 120])
    t_flow.setStyle(TableStyle([
        ('BOX', (0,0), (-1,-1), 1, colors.HexColor("#718096")),
        ('BACKGROUND', (0,0), (-1,-1), colors.HexColor("#F7FAFC")),
        ('VALIGN', (0,0), (-1,-1), 'MIDDLE'),
        ('TOPPADDING', (0,0), (-1,-1), 6),
        ('BOTTOMPADDING', (0,0), (-1,-1), 6),
    ]))
    story.append(t_flow)

    story.append(PageBreak())

    # =========================================================================
    # PAGE 10: 6.3 ARCHITECTURE & 6.4 USE CASE
    # =========================================================================
    story.append(Paragraph("6.3 Proposed Architecture", subsec_heading))
    story.append(Paragraph("The VetCare Pro system is divided into four distinct architectural layers:", body_style))

    arch_layers = [
        ("Presentation Layer", "Provides the cross-platform Flutter user interface, featuring interactive dashboard cards (Heart Rate, Temperature, Activity, SpO2, Battery), real-time connection toggles, and data tables."),
        ("Application & Processing Layer", "Powered by GetX controllers (BleController, MqttService, NetworkService, ConnectivityService) executing stream parsing, auto-reconnection, vital threshold validation, and alert dispatch."),
        ("Communication & Telemetry Layer", "Manages local BLE GATT client/server sessions with dynamic MTU negotiation, as well as cloud MQTT messaging over TCP port 1883 with the EMQX public broker."),
        ("Perception & Hardware Layer", "Includes the ESP32 dual-core microcontroller, MAX30102 PPG pulse oximeter, DS18B20/thermistor temperature probe, MPU6050 3-axis motion sensor, and the SPI micro-SD card edge logging module.")
    ]
    for layer, desc in arch_layers:
        story.append(Paragraph(f"<b>{layer}:</b> {desc}", bullet_style))

    story.append(Spacer(1, 8))
    story.append(Paragraph("6.4 Use Case Diagram", subsec_heading))
    story.append(Paragraph("<b>Major Actors:</b>", body_style))
    story.append(Paragraph("&bull; <b>Pet Parent / Owner:</b> Pairs collar, inspects live vitals, views activity, receives alerts, and browses logs.", bullet_style))
    story.append(Paragraph("&bull; <b>Veterinary Doctor / Clinician:</b> Configures vital threshold boundaries, reviews longitudinal telemetry, and diagnoses ailments.", bullet_style))
    story.append(Paragraph("&bull; <b>Wearable Node (ESP32):</b> Samples sensors, serializes JSON packets, publishes to MQTT, streams to BLE, and writes to SD card.", bullet_style))
    story.append(Paragraph("&bull; <b>Cloud MQTT Broker:</b> Facilitates pub/sub message routing between remote collars and mobile clients.", bullet_style))

    story.append(Spacer(1, 4))
    story.append(Paragraph("<b>Major Use Cases:</b>", body_style))
    ucs = [
        "Scan and Connect Collar via Bluetooth Low Energy (BLE)",
        "Toggle Network State & Synchronize with MQTT Cloud Broker",
        "Monitor Real-Time Vital Signs (Heart Rate, SpO2, Temperature)",
        "Track Physical Activity (Step Counts) and Spatial Orientation (Pitch, Roll)",
        "Inspect Collar Battery Potential and Low-Battery Alerts",
        "Trigger Audio-Visual Notifications for Abnormal Vital Thresholds",
        "Ingest, Parse, and Deduplicate Offline SD-Card CSV Logs (health_log.csv)",
        "Search, Filter, and Export Historical Health Telemetry Records"
    ]
    for uc in ucs:
        story.append(Paragraph(f"&bull; {uc}", bullet_style))

    story.append(PageBreak())

    # =========================================================================
    # PAGE 11: 6.5 DFD & 6.6 ER DIAGRAM
    # =========================================================================
    story.append(Paragraph("6.5 Data Flow Diagram (DFD)", subsec_heading))
    story.append(Paragraph(
        "<b>Level-0 DFD (Context Level):</b> Represents VetCare Pro as a single unified process (0.0) interfacing three external entities: the Wearable Collar Node (ESP32), the User/Veterinarian, and the Cloud MQTT Broker. Sensor frames flow into the system, and real-time biometric metrics, warnings, and reports flow out to the user.",
        body_style
    ))
    story.append(Paragraph(
        "<b>Level-1 DFD Processes:</b><br/>" +
        "1.0 <i>Biometric Data Acquisition & Edge Conditioning</i> (Reads analog/digital lines, filters artifacts)<br/>" +
        "2.0 <i>Multi-Channel Telemetry Routing</i> (Evaluates network state and directs to MQTT, BLE, or SD card)<br/>" +
        "3.0 <i>Mobile Stream Ingestion & Decoding</i> (BleController & MqttService parse incoming JSON strings)<br/>" +
        "4.0 <i>Vital Threshold Validation & Alert Dispatch</i> (Evaluates parameters against safe physiological ranges)<br/>" +
        "5.0 <i>Historical Record Persistence & CSV Engine</i> (Buffers records and renders interactive tabular logs)",
        body_style
    ))

    story.append(Spacer(1, 6))
    story.append(Paragraph("6.6 ER Diagram (Entity-Relationship Model)", subsec_heading))
    story.append(Paragraph("The database and telemetry persistence model includes the following core entities:", body_style))
    story.append(Paragraph("&bull; <b>Pet Profile:</b> <code>Pet_ID</code> (PK), <code>Pet_Name</code>, <code>Species</code>, <code>Breed</code>, <code>Age</code>, <code>Device_ID</code> (FK)", bullet_style))
    story.append(Paragraph("&bull; <b>Wearable Device:</b> <code>Device_ID</code> (PK), <code>MAC_Address</code>, <code>Battery_Voltage</code>, <code>Connection_Mode</code>", bullet_style))
    story.append(Paragraph("&bull; <b>Telemetry Record:</b> <code>Record_ID</code> (PK), <code>Device_ID</code> (FK), <code>Timestamp</code>, <code>BPM</code>, <code>SpO2</code>, <code>TempF</code>, <code>Steps</code>, <code>Pitch</code>, <code>Roll</code>", bullet_style))
    story.append(Paragraph("&bull; <b>Alert Log:</b> <code>Alert_ID</code> (PK), <code>Record_ID</code> (FK), <code>Timestamp</code>, <code>Metric_Name</code>, <code>Breached_Value</code>, <code>Severity</code>", bullet_style))
    story.append(Paragraph("&bull; <b>Relationships:</b> Pet Profile (1) → (1) Wearable Device; Wearable Device (1) → (N) Telemetry Record; Telemetry Record (1) → (0..N) Alert Log.", bullet_style))

    story.append(PageBreak())

    # =========================================================================
    # PAGE 12 & 13: 7. MODULES OF THE SYSTEM
    # =========================================================================
    story.append(Paragraph("7. Modules of the System -", sec_heading))

    mods_p1 = [
        ("7.1 Microcontroller & Biosensor Interfacing Module (ESP32)",
         "Executes embedded firmware on the ESP32 node. Interfaced to the MAX30102 sensor via I2C for infrared and red PPG sampling to derive Heart Rate (BPM) and blood oxygen saturation (SpO2). Digital temperature sensors (DS18B20/thermistor) measure peripheral body temperature calibrated to normal animal ranges (99.5°F–102.5°F). The MPU6050 IMU samples linear acceleration and angular velocity to accumulate steps and compute Pitch/Roll tilt angles to assess pet posture."),
        
        ("7.2 Bluetooth Low Energy (BLE) Communication Module",
         "Implemented in the Flutter application using <code>flutter_blue_plus</code> and managed by <code>BleController</code>. Handles Android runtime permissions (Bluetooth Scan, Connect, Location), scans for advertising devices, establishes low-power connections, negotiates MTU up to 512 bytes, and discovers GATT characteristics. Receives notification streams and performs UTF-8 cleaning and null-byte stripping."),
        
        ("7.3 MQTT Cloud Telemetry Module",
         "Managed by <code>MqttService</code> using <code>mqtt_client</code>. Maintains asynchronous TCP socket connections to the public EMQX cloud broker (<code>broker.emqx.io:1883</code>). Subscribes to telemetry topics (<code>health/esp32/data</code>) to ingest incoming data from remote ESP32 devices and publishes commands to <code>health/esp32/cmd</code>. Features automatic reconnect handlers and keep-alive pingers."),
        
        ("7.4 Network & Connectivity Switching Module",
         "Engineered with <code>ConnectivityService</code> and <code>NetworkService</code>. Continuously tracks device network adapters (Wi-Fi, Mobile Data, or None). Allows manual toggle of internet simulation and dynamically switches ingestion priority: when active internet and MQTT are available, cloud telemetry is prioritized; otherwise, it seamlessly falls back to direct BLE GATT streaming.")
    ]

    for m_title, m_desc in mods_p1:
        story.append(Paragraph(m_title, subsec_heading))
        story.append(Paragraph(m_desc, body_style))
        story.append(Spacer(1, 3))

    story.append(PageBreak())

    # =========================================================================
    # PAGE 13: 7. MODULES (CONTINUED)
    # =========================================================================
    mods_p2 = [
        ("7.5 Real-Time Telemetry Dashboard Module",
         "The user-facing presentation layer in <code>MyHomePage</code> and <code>ui.dart</code>. Displays a responsive Material 3 layout with themed gradient cards: <b>Temperature</b> (thermostat icon, °F), <b>Heart Rate</b> (cardiac pulse icon, BPM), <b>Activity / Steps</b> (pedometer icon), <b>SpO2</b> (blood drop icon, %), and <b>Battery Voltage</b>. Dynamically reflects connection source ('MQTT Server' or 'Bluetooth')."),
        
        ("7.6 Offline Storage & SD-Card Logging Module",
         "Integrated into the ESP32 hardware and the Flutter <code>LogsScreen</code>. The ESP32 writes sensor frames to an onboard SD card during network failure. The mobile app automatically scans local paths (<code>/storage/emulated/0</code>, external SD mount points) for <code>health_log.csv</code> and <code>mqtt_log.csv</code>, removes duplicate entries using timestamp hashing, and presents historical records in a scrollable <code>DataTable</code>."),
        
        ("7.7 Historical Analytics and Reporting Module",
         "Aggregates stored telemetry across paired collars and past sessions. Enables clinicians to filter records by date/time, inspect individual device logs (<code>DeviceLogsScreen</code>), review raw and parsed payloads, and export data for longitudinal veterinary assessment.")
    ]

    for m_title, m_desc in mods_p2:
        story.append(Paragraph(m_title, subsec_heading))
        story.append(Paragraph(m_desc, body_style))
        story.append(Spacer(1, 4))

    story.append(PageBreak())

    # =========================================================================
    # PAGE 14: 8. REQUIREMENTS & 9. EXPECTED OUTCOME
    # =========================================================================
    story.append(Paragraph("8. Requirements Specification -", sec_heading))
    story.append(Paragraph("8.1 Hardware Requirements", subsec_heading))

    hw_table_data = [
        [Paragraph("<b>Hardware Component</b>", table_header), Paragraph("<b>Minimum Requirement / Model</b>", table_header), Paragraph("<b>Purpose</b>", table_header)],
        [Paragraph("Microcontroller Unit", table_cell), Paragraph("ESP32-WROOM-32 (Dual Core 240MHz, 520KB SRAM)", table_cell), Paragraph("Primary edge processing, BLE & Wi-Fi transmitter", table_cell)],
        [Paragraph("Pulse & SpO2 Sensor", table_cell), Paragraph("MAX30102 / Optical PPG Pulse Sensor", table_cell), Paragraph("Non-invasive heart rate and oxygen saturation acquisition", table_cell)],
        [Paragraph("Temperature Sensor", table_cell), Paragraph("DS18B20 / Contact Waterproof Thermistor", table_cell), Paragraph("Body temperature measurement in °F", table_cell)],
        [Paragraph("Motion / IMU Sensor", table_cell), Paragraph("MPU6050 (3-Axis Accelerometer + Gyroscope)", table_cell), Paragraph("Pedometer step count, Pitch & Roll posture tracking", table_cell)],
        [Paragraph("Edge Storage Module", table_cell), Paragraph("Micro-SD Card SPI Adapter + 8GB Class 10 Card", table_cell), Paragraph("Onboard offline CSV telemetry logging (health_log.csv)", table_cell)],
        [Paragraph("Power Supply", table_cell), Paragraph("3.7V 1000mAh Rechargeable Li-Po Battery + TP4056", table_cell), Paragraph("Wearable collar mobile power source", table_cell)],
        [Paragraph("Mobile Device", table_cell), Paragraph("Android Smartphone (Android 8.0+ / API 26+)", table_cell), Paragraph("Host handset running the Flutter telemetry dashboard", table_cell)],
        [Paragraph("Workstation PC", table_cell), Paragraph("Intel Core i3 / AMD Ryzen 3, 8GB RAM, 256GB SSD", table_cell), Paragraph("Development workstation for Flutter and C++ firmware", table_cell)]
    ]
    t_hw = Table(hw_table_data, colWidths=[120, 190, 200])
    t_hw.setStyle(TableStyle([
        ('BACKGROUND', (0,0), (-1,0), c_primary),
        ('GRID', (0,0), (-1,-1), 0.5, colors.HexColor("#CBD5E0")),
        ('VALIGN', (0,0), (-1,-1), 'MIDDLE'),
        ('ROWBACKGROUNDS', (0,1), (-1,-1), [colors.white, c_light]),
        ('TOPPADDING', (0,0), (-1,-1), 4),
        ('BOTTOMPADDING', (0,0), (-1,-1), 4),
    ]))
    story.append(t_hw)

    story.append(Spacer(1, 8))
    story.append(Paragraph("8.2 Software Requirements", subsec_heading))

    sw_table_data = [
        [Paragraph("<b>Software / Technology</b>", table_header), Paragraph("<b>Specification / Version</b>", table_header), Paragraph("<b>Purpose</b>", table_header)],
        [Paragraph("Operating System", table_cell), Paragraph("Windows 10 / 11 / Linux (Workstation) & Android OS", table_cell), Paragraph("Development and deployment host environments", table_cell)],
        [Paragraph("Mobile Framework", table_cell), Paragraph("Flutter SDK (v3.6.1+)", table_cell), Paragraph("Cross-platform mobile application development", table_cell)],
        [Paragraph("Programming Languages", table_cell), Paragraph("Dart (Application) & C / C++ (ESP32 Firmware)", table_cell), Paragraph("Mobile client and embedded microcontroller logic", table_cell)],
        [Paragraph("State Management", table_cell), Paragraph("GetX (v4.7.2)", table_cell), Paragraph("Reactive controllers, dependency injection & routing", table_cell)],
        [Paragraph("Bluetooth Library", table_cell), Paragraph("flutter_blue_plus (v1.34.5)", table_cell), Paragraph("BLE scanning, connection management & GATT streaming", table_cell)],
        [Paragraph("Cloud IoT Protocol", table_cell), Paragraph("MQTT Client (v10.2.0) / broker.emqx.io", table_cell), Paragraph("Low-bandwidth remote pub/sub telemetry streaming", table_cell)],
        [Paragraph("File & Storage Tools", table_cell), Paragraph("path_provider, file_picker", table_cell), Paragraph("Local SD card discovery and CSV file parsing", table_cell)],
        [Paragraph("IDE & Toolchain", table_cell), Paragraph("VS Code / PlatformIO / Arduino IDE", table_cell), Paragraph("Source code authoring, debugging, and flashing", table_cell)],
        [Paragraph("Version Control", table_cell), Paragraph("Git & GitHub", table_cell), Paragraph("Distributed version control and repository tracking", table_cell)]
    ]
    t_sw = Table(sw_table_data, colWidths=[120, 190, 200])
    t_sw.setStyle(TableStyle([
        ('BACKGROUND', (0,0), (-1,0), c_accent),
        ('GRID', (0,0), (-1,-1), 0.5, colors.HexColor("#CBD5E0")),
        ('VALIGN', (0,0), (-1,-1), 'MIDDLE'),
        ('ROWBACKGROUNDS', (0,1), (-1,-1), [colors.white, c_light]),
        ('TOPPADDING', (0,0), (-1,-1), 4),
        ('BOTTOMPADDING', (0,0), (-1,-1), 4),
    ]))
    story.append(t_sw)

    story.append(Spacer(1, 8))
    story.append(Paragraph("9. Expected Outcome -", sec_heading))
    story.append(Paragraph("The successful realization of VetCare Pro delivers:", body_style))
    eouts = [
        "A working, lightweight, non-invasive IoT wearable collar tailored for domestic pets.",
        "Accurate, real-time vital sign acquisition (Heart Rate, SpO2, Temperature, Steps, Pitch/Roll).",
        "Sub-second local telemetry streaming via Bluetooth Low Energy to the Flutter mobile app.",
        "Remote cloud telemetry streaming via MQTT, allowing pet owners to monitor vitals over the internet.",
        "Zero-loss edge resilience: automatic persistence of un-synced frames into SD-card CSV files during disconnections.",
        "Intelligent threshold validation triggering visual and audio warnings during critical vital breaches.",
        "Comprehensive historical health logs presented in structured, searchable, and exportable tabular views.",
        "Significantly reduced clinical anxiety in animals by shifting routine monitoring into the home environment."
    ]
    for eo in eouts:
        story.append(Paragraph(f"&bull; {eo}", bullet_style))

    story.append(PageBreak())

    # =========================================================================
    # PAGE 15: 10. FUTURE SCOPE & 11. REFERENCES
    # =========================================================================
    story.append(Paragraph("10. Future Scope -", sec_heading))
    story.append(Paragraph("The proposed system can be expanded through several future enhancements:", body_style))
    fscopes = [
        "<b>Edge TinyML Integration:</b> Deploying lightweight machine learning models directly onto the ESP32 for autonomous classification of cardiac arrhythmias and abnormal limping/gait.",
        "<b>Ultra-Low-Power GPS Tracking:</b> Integrating a compact GNSS receiver to enable outdoor geo-fencing and instant escape alerts.",
        "<b>Veterinary ERP & Cloud EHR Bridges:</b> Establishing FHIR-compliant REST APIs to synchronize telemetry records directly with veterinary hospital practice management platforms.",
        "<b>Automated Emergency SOS Dispatch:</b> Integrating SMS/Telephony gateways (Twilio, Firebase Cloud Messaging) to alert on-call veterinarians automatically during critical hypoxia or hypothermia.",
        "<b>Custom Micro-PCB Miniaturization:</b> Fabricating a rigid-flex multi-layer PCB enclosure to reduce collar weight under 35 grams, suitable for small felines.",
        "<b>Kinetic & Solar Energy Harvesting:</b> Incorporating micro-solar or animal-motion piezoelectric harvesters to prolong collar battery longevity."
    ]
    for fs in fscopes:
        story.append(Paragraph(f"• {fs}", bullet_style))

    story.append(Spacer(1, 10))
    story.append(Paragraph("11. References –", sec_heading))

    refs = [
        "[1] S. B. Baker, W. Xiang, and I. Atkinson, \"Internet of Things for smart healthcare: Technologies, challenges, and opportunities,\" <i>IEEE Access</i>, vol. 5, pp. 26521–26544, 2017.",
        "[2] R. Brugarolas, T. Latif, J. Dieffenderfer, K. Walker, S. Yuschak, B. L. Sherman, and A. Bozkurt, \"Wearable physiological sensors for canine welfare and human-canine communication,\" <i>IEEE Sensors Journal</i>, vol. 18, no. 12, pp. 4914–4924, 2018.",
        "[3] A. Al-Zubaidi, et al., \"Real-time animal health monitoring using IoT and wireless sensor networks,\" <i>IEEE Internet of Things Journal</i>, vol. 8, no. 14, pp. 11200–11212, 2021.",
        "[4] A. Taivalsaari and T. Mikkonen, \"A roadmap to the programmable world: Software challenges in the IoT era,\" <i>IEEE Software</i>, vol. 34, no. 1, pp. 72–80, 2017.",
        "[5] Flutter Documentation, \"Building high-performance cross-platform client applications using Flutter and Dart,\" <i>Google Open Source Documentation</i>, 2024. [Online]. Available: https://flutter.dev",
        "[6] Espressif Systems, \"ESP32 Series Technical Reference Manual & BLE GATT Architecture,\" <i>Espressif Systems</i>, Document Version 4.8, 2023.",
        "[7] OASIS Standard, \"MQTT Version 3.1.1 & 5.0 Specification,\" <i>OASIS Open Standard Organization</i>, 2019. [Online]. Available: https://docs.oasis-open.org/mqtt/mqtt/v5.0/mqtt-v5.0.html"
    ]
    for r in refs:
        story.append(Paragraph(r, ParagraphStyle('Ref', parent=body_style, fontSize=8.2, leading=12, spaceAfter=4)))

    doc.build(story, canvasmaker=NumberedCanvas)
    print(f"Successfully generated PDF at: {filename}")

if __name__ == "__main__":
    out_path = sys.argv[1] if len(sys.argv) > 1 else "VetCare_Pro_Mini_Project_Synopsis.pdf"
    build_pdf(out_path)
