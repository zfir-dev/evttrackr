// Creates a made-up event that is open for registration, for scratch orgs.
// Run with: sf apex run --file scripts/apex/sample-data.apex
Datetime startsAt = Datetime.now().addDays(14);
evttrackr_EvtTrackrEvent__c evt = new evttrackr_EvtTrackrEvent__c(
    Name = 'Harbour Lights Meetup',
    evttrackr_Description__c = 'A made-up evening of short talks and snacks.',
    evttrackr_StartDateTime__c = startsAt,
    evttrackr_EndDateTime__c = startsAt.addHours(3),
    evttrackr_Venue__c = 'Example Hall, 1 Sample Street',
    evttrackr_Capacity__c = 50,
    evttrackr_RegistrationOpen__c = true
);
insert evt;
System.debug('Event ' + evt.Id + ': open /EvtRegister?eventId=' + evt.Id + ' on your site to register.');
