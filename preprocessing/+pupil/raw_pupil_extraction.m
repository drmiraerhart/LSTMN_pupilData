function pupil_ts_raw = raw_pupil_extraction(eyetrackfile, Name, NrScans, Tot_Scan, TR) 

NrDummy= Tot_Scan - NrScans; 

load('subject')
pupil_ts_raw = pupil.importData(subject, 'con', eyetrackfile, NrScans, NrDummy, TR);
end