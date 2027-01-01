@IsTest
private class AdasheLeadConversionMemberInvitationTest {
    @IsTest
    static void convertedLeadCreatesMemberAndSendsOneInvitation() {
        AdasheLeadConversionMemberInvitation.registrationUrlOverride =
            'https://adashe.example.test/adashe/SelfRegister';

        Lead leadRecord = new Lead(
            FirstName = 'Ada',
            LastName = 'Okafor',
            Company = 'Individual Applicant',
            Email = 'ada.okafor@example.test',
            Phone = '+2348012345678',
            Status = 'Open - Not Contacted'
        );
        insert leadRecord;

        LeadStatus convertedStatus = [
            SELECT MasterLabel
            FROM LeadStatus
            WHERE IsConverted = true
            LIMIT 1
        ];
        Database.LeadConvert conversion = new Database.LeadConvert();
        conversion.setLeadId(leadRecord.Id);
        conversion.setConvertedStatus(convertedStatus.MasterLabel);
        conversion.setDoNotCreateOpportunity(true);
        Database.LeadConvertResult conversionResult = Database.convertLead(conversion);
        System.assert(conversionResult.isSuccess(), 'Lead conversion should succeed.');

        AdasheLeadConversionMemberInvitation.Request request =
            new AdasheLeadConversionMemberInvitation.Request();
        request.leadId = leadRecord.Id;

        Test.startTest();
        List<AdasheLeadConversionMemberInvitation.Result> results =
            AdasheLeadConversionMemberInvitation.processConvertedLeads(
                new List<AdasheLeadConversionMemberInvitation.Request>{ request }
            );
        Test.stopTest();

        System.assertEquals(1, results.size());
        System.assertEquals(true, results[0].memberCreated);
        System.assertEquals(true, results[0].invitationSent);

        Contact convertedContact = [
            SELECT Id, Name, Email, Phone
            FROM Contact
            WHERE Id = :conversionResult.getContactId()
        ];
        Member__c member = [
            SELECT Id, Name, Contact__c, Email__c, Phone__c,
                   Invitation_Status__c, Portal_Registration_Status__c
            FROM Member__c
            WHERE Contact__c = :convertedContact.Id
            LIMIT 1
        ];
        System.assertEquals(convertedContact.Name, member.Name);
        System.assertEquals(convertedContact.Id, member.Contact__c);
        System.assertEquals(convertedContact.Email, member.Email__c);
        System.assertEquals(convertedContact.Phone, member.Phone__c);
        System.assertEquals('Sent', member.Invitation_Status__c);
        System.assertEquals('Invited', member.Portal_Registration_Status__c);
        System.assertEquals(1, Limits.getEmailInvocations());

        Test.startTest();
        List<AdasheLeadConversionMemberInvitation.Result> repeatResults =
            AdasheLeadConversionMemberInvitation.processConvertedLeads(
                new List<AdasheLeadConversionMemberInvitation.Request>{ request }
            );
        Test.stopTest();

        System.assertEquals(false, repeatResults[0].memberCreated);
        System.assertEquals(1, [
            SELECT COUNT()
            FROM Member__c
            WHERE Contact__c = :convertedContact.Id
        ]);
        System.assertEquals(1, Limits.getEmailInvocations(),
            'A repeated conversion event must not send a second invitation.');
    }
}