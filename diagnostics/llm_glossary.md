Kyon diagnostics glossary (facts about the report fields; meanings marked "not documented" must not be guessed).

Robot: Kyon quadruped; the configuration varies and the report's robot line lists the joints present.
  Legs N = 1..4: hip_roll_N, hip_pitch_N, knee_pitch_N; with wheels also ankle_yaw_N and wheel_joint_N.
  Optional arms A = 1..2: shoulder_yaw_A, shoulder_pitch_A, elbow_pitch_A, wrist_pitch_A, wrist_yaw_A; grippers dagana_A_clamp_joint.
  Each joint has one EtherCAT drive; hardware ids like A0368 are drive serials.
Which leg number is front or rear, left or right: not documented.

Diagnostics sources:
- /xbot/joint/<joint>/<check>: statistics over a 1 s window of about 1000 samples ("n = 1001").
  joint_position (rad), joint_pos_err (measured minus reference, rad), joint_velocity (rad/s), joint_torque (Nm),
  joint_delta_pos_ref (reference jumps; published only when the reference changes, so gaps are normal).
- Check messages: "too close to limits (5% margin)" is a WARN; "outside limits" is an ERROR;
  "torque rms too high (above 1/3 of rated torque)" is a WARN for sustained load. A plain "mean, std, min, max" message means OK.
- /xbot/joint/<joint>/joint_status: drive state in one line:
  temp: A/B = motor temperature / drive board temperature, both in C (B is not a limit and not ambient).
  Either one above 65 C makes joint_status a WARN, above 75 C an ERROR, even without a drive warning or fault.
  warn: number of drive warnings in the window (equals warn_count; 1001 means a warning in every sample).
  fault: drive fault counter (equals fault_count). last_err: last error or warning code reported by the drive.
  motor_status: the drive's CiA 402 statusword (object 0x6041), low byte. Bit 0 (rtso) is not the standard
  bit: it is the drive's STO safety input, 1 = released, 0 = Safe Torque Off active (hardware safety line). Bits: 1 switched on,
  2 operation enabled (oe), 3 fault, 4 voltage enabled, 5 quick stop (0 = quick stop active), 6 switch on disabled, 7 warning.
  55 = Operation enabled (normal); 183 = 55 + warning bit 7 (a warning is not a fault and does not change the drive state;
  its cause is in last_err); 48 = rtso, switched on and oe all 0: STO is active, operation is not enabled and the joint produces no torque.
  rtso: 0 on all drives together means the hardware safety line stopped the robot; what opened it (emergency stop button, power,
  wiring) is not in the report. oe: 0 with rtso: 1 means the drive was disabled or faulted without STO.
  safe: true is XBot2's software safety flag, shared by all joints. XBot2 sets it when a drive leaves operation enabled, when a
  command is invalid or outside limits, or on request; so after an STO it is a consequence, not the cause. When
  "safety_enabled changed 0 -> 1" is followed by a text in brackets, that is the first cause, recorded by XBot2; the joint it names is
  the one that triggered, all others only follow. Without it, the cause is not known. A reference outside its limits, invalid or jumping
  comes from the software that sends the commands, not from the joint. A request comes from an operator or a program.
  With oe: 0 the joint does not hold position and may move under gravity.
- Checks of /xbot/joint/<joint>/ for faults that the drive does not report, present only when enabled:
  joint_frozen_time (s): how long the motor encoder reading has not changed while the reference moves. Above 0.1 s is a frozen encoder.
  joint_no_torque_time (s): how long the motor has given under 20% of a clearly demanded torque. With warn and fault at 0 it is a motor
  or drive that lost torque without reporting it; with last_err MxTorLmt it is a severe torque limit.
- Drive codes (last_err): Synapticon SOMANET error report codes (object 0x203F), listed in full at the end.
  Seen on Kyon: MxTorLmt raises the warning counter, not the fault counter. ExAnSnsr came with a fault at 89 C motor
  temperature; which sensor is wired as external analog input on Kyon is not documented.
- The same warning code on many drives in the same window points to a shared cause (the motion, the controller, power or the
  EtherCAT bus); it does not by itself mean that each drive or encoder is faulty.
- /xbot/power/power_board/vbatt reads 0.0 V in every recorded run while the robot operates: the reading is not valid and is not an undervoltage.
- /xbot/thread/<thread>/load: real-time thread load; rt_main is the 1 kHz control thread.

Synapticon SOMANET error report codes (object 0x203F), from https://doc.synapticon.com/node/sw5.1/errors_warnings/error_report_object.html
Format: CODE (0x603F error code): meaning. Meanings refer to recent firmware and may differ in older releases.
Rows marked with a drive family apply only to it; Kyon's drive model and firmware are not documented.
No fault:
  NoFault: no fault reported.
User-defined protection:
  PuOcA, PuOcB, PuOcC (0x2220): phase A, B or C current above the user over-current threshold (0x2006:3).
  PuUv (0x3220): DC bus voltage below the user threshold (0x2006:1) while power is applied.
  PuOv (0x3210): DC bus voltage above the user threshold (0x2006:2).
Hardware protection:
  PhUdef (0x5300): malfunction of the protection circuit.
  PhFault (0x5300): generic hardware fault; on Circulo one of over-current, under/over-voltage, over-temperature, dead-time, shoot-through or watchdog.
  PhWtdg (0x5300): the hardware protection missed its periodic watchdog tick.
  PhDeadTA, PhDeadTB, PhDeadTC, PhDeadTD (0x2250): PWM dead-time of phase A, B, C or D below the manufacturer minimum (shoot-through risk).
  PhOvUvOt (0x3331): over-voltage, under-voltage or over-temperature; thresholds depend on the drive; not reported by Integro.
  PhOc (0x2220): phase or DC bus current above the manufacturer limit.
  PhBrkOc (0x5300): brake over-current.
  PhGndOc (0x5300): ground over-current.
  PhUv (0x3220): DC bus under-voltage (Node rev. C below 9.75 V, Integro below 18 V; not expected on Circulo or other Nodes).
  PhOv (0x3210): DC bus over-voltage (Node rev. C above 62 V, Integro above 60 or 65 V by revision; not expected on Circulo or other Nodes).
  PhOcA, PhOcB, PhOcC (0x2220): motor current in phase A, B or C above the manufacturer limit.
Gate driver protection (all 0x5300 except PhOtW):
  PhUvLo: gate driver under-voltage lockout. PhOtShD: gate driver over-temperature shutdown. PhOtW (0x4310): gate driver over-temperature warning.
  PhOcFtAh, PhOcFtAl, PhOcFtBh, PhOcFtBl, PhOcFtCh, PhOcFtCl: VDS over-current on the phase A, B or C high-side (h) or low-side (l) MOSFET.
  PhUvChP: charge pump (VCP) or VGLS under-voltage.
  PhGtDfAh, PhGtDfAl, PhGtDfBh, PhGtDfBl, PhGtDfCh, PhGtDfCl: gate drive fault on the phase A, B or C high-side (h) or low-side (l) MOSFET.
  PhGtDCfg: gate driver configuration error.
Safety:
  SfeDiIvd (0x5300): the two STO-SBC safety input channels disagree.
  SfeFault (0x5300): safety hardware fault from broken internal hardware.
BiSS encoder (all 0x7303/0x7304):
  BisErBit: encoder error bit set. BisWnBit: encoder warning bit set. BisAcBit: no acknowledge from the encoder.
  BisSrtBt: no start bit from the encoder. BisSloLo: data line (SLO) stuck low. BisFrame: frame longer than 64 bits.
  BisCrc: CRC mismatch on encoder data. BisRegEr: register read or write failed during initialisation.
SSI encoder (all 0x7303/0x7304):
  SsiFrame: frame longer than 256 bits. SsiDtaLo: data line stuck low. SsiDtaHi: data line stuck high after the frame.
  SsiChksm: parity mismatch on encoder data.
Incremental encoder, QEI (all 0x7303/0x7304):
  QeiLsTck: ticks between index pulses differ from the configured resolution. QeiNoIdx: index pulse not found.
  QeiOpnWr: an A or B differential line is disconnected.
Hall sensor:
  HallSeq (0x7303/0x7304): invalid hall value (000 or 111) or invalid transition.
A-format encoder (all 0x7303/0x7304):
  AftFrame: frame error, usually a wrong transmission speed. AftTmout: encoder did not answer. AftCrc: CRC mismatch, usually noise.
  AftBatt: battery alarm. AftMTErr: multiturn error. AftOvFlw: overflow alarm. AftOvSpd: over-speed alarm. AftMemEr: memory error.
  AftSTErr: single-turn error. AftPSErr: PS error. AftBusyF: busy flag. AftMemBs: memory busy flag. AftOvTmp: encoder temperature warning.
  AftIncEr: incremental signal error.
Integrated encoder:
  DntUsJtg (0x6320): warning not to use JTAG while multiturn is enabled.
  EncMtPd (0x7300/0x7304): multiturn battery power fully lost at startup; multiturn count lost.
  EncMtLos (0x7303/0x7304): multiturn battery below the error threshold at startup; multiturn count lost.
  EncMtBat (0x7300/0x7304): multiturn battery below the warning threshold at startup.
  EncMtPos (0x7300/0x7304): untraceable fast position change at startup.
  EncMtStp (0x7300/0x7304): multiturn startup failed (communication, EEPROM or configuration).
  EncMtCfg (0x7300/0x7304): multiturn configuration changed (CRC mismatch at startup).
  EncMtCtr (0x7300/0x7304): stored multiturn count fails its CRC at startup.
  EncMtErr (0x7300/0x7304): general multiturn error at startup.
  EncPosEr (0x7300/0x7304): absolute position inconsistent; the next startup may be off by up to one pole pair.
  EncBusy (0x7303/0x7304): encoder gives no position, so Operation enabled cannot be entered.
  EncEepro (0x7303/0x7304, Circulo): integrated encoder EEPROM corrupted, configuration lost.
  EncFileE (0x7303/0x7304, Circulo): restoring the encoder configuration from its backup file failed.
Generic sensor:
  SnsrAngl (0x7300/0x7303/0x7304): electrical angle or commutation offset detection failed, or the motor did not move to find the index.
  SnsrCfg (0x6320/0x7303/0x7304): invalid or missing encoder configuration, or encoder initialisation failed.
  HwRsrcEr (0x7303/0x7304): sensor type not supported on that port.
  IvldGpio (0x7303/0x7304/0x6320): invalid GPIO configuration.
  SnsrBatt (0x7303/0x7304): encoder battery missing, or multiturn count lost.
  SkpCycls (0x7303/0x7304): serial encoder service running slower than 16 kHz.
  EncSmplT (0x7303/0x7304): encoder sampling period cannot be met.
Brake:
  BrkNtRls (0x7121): pin brake did not release (displacement not reached with the configured torque).
  BkHiPull, BkHiHold (0x6320): brake pull or hold voltage set above the DC bus voltage.
  BkPlTout (0x6320): pin brake release took longer than the pull time (warning).
Parameters (all 0x6320; configuration errors, usually at start or on a parameter change):
  IvldOfst: commutation offset invalid. IvldOpmd: unsupported operation mode. ZeroMxI: max current zero or negative.
  ZeroMxT: max torque zero or negative. ZeroMxMS: max motor speed zero or negative. ZeroMxP: max power zero or negative.
  IvldPara: invalid parameter. SwLimOut: software position limit outside the encoder range. SiVelPfx: velocity scaling prefix out of range.
  SiVelTim: velocity scaling time factor out of range. IvldFeed: feed constant is zero.
Motion control (limits active during motion):
  MxPwrLmt (0x5200): maximum power limit active; torque limited.
  FollwErr (0x8611): position outside the following error window.
  MxTorLmt (0x5200): maximum torque limit active; target or demand torque limited.
  MxMSLmt (0x5200): maximum motor speed limit active; velocity limited.
  SwPosLmt (0x5300/0x8612): software position limit active; position limited.
  PosRgLmt (0x8612): encoder range limit active; target position limited.
  IntgrLmt (0x5200): PID integral part limited.
  PosLmAct, NegLmAct (0x5300): positive or negative limit switch reached.
Communication:
  CyclicHb (0x7500): master stopped sending cyclic PDOs within 100 ms (communication keep-alive lost).
  OsCmdCol (0x7500): new OS command sent before the previous result was read.
Thermal protection:
  I2tActv (0x2350/0x2351): I2t protection active; torque limited to the motor's rated values to prevent overheating.
  StallAct (0x2350): stall protection active; torque limited to rated values to prevent overheating.
Homing:
  HmInvMth (0x6320): invalid homing method. HmIvSwSt (0x5300): unexpected switch state at the end of homing.
Internal:
  Intern01, Intern02, Intern03 (0x5300): internal drive error. Intern04 (0x7500): drive service skipping cycles.
  Intern05 (0x7500): motion service skipping cycles.
Filter settings (all 0x6320; configuration errors):
  VeFiFcLo, VeFiFcHi: velocity filter cut-off below 5 Hz or above 2000 Hz. PoFiFcLo, PoFiFcHi: same for the position filter.
  VffFcLo, VffFcHi: same for the velocity feed-forward filter. NhFiFcHi: notch centre above 2000 Hz. NhFiPara: invalid notch parameters.
General:
  InvConf (0x6320): configuration file save did not complete; file not loaded.
  InterLck (0x5300): interlock digital input low; fault reaction triggered.
  SkpCycls (0xF002): motion or drive service running slower than 4 kHz.
  CtrlCyEx (0xF002): control loop slower than 4 kHz (warning).
Temperature:
  PhOtCore (0x4210): core temperature above its limit (105 C; 107 C on Integro).
  PhOtDriv (0x4310): drive temperature above its limit (100 C; 145 C on Integro, 90 C on Node rev. C).
External sensor:
  ExAnSnsr (0x7300): scaled external analog sensor output above the upper or below the lower threshold (0x2038:11, 0x2038:12).
Diagnostics:
  DiagErr (0x6320): error triggered by diagnostic OS command 16.
