@IsTest
private class AdashePortalUserMemberLinkServiceTest {
    @IsTest
    static void linksRegisteredPortalUserAndUpdatesRegistrationStatus() {
        Contact contactRecord = new Contact(
            FirstName = 'Portal',
            LastName = 'Applicant',
            Email = 'portal.applicant@example.test'
        );
        insert contactRecord;

        Member__c member = new Member__c(
            Name = 'Portal Applicant',
            Contact__c = contactRecord.Id,
            Email__c = contactRecord.Email,
            Invitation_Status__c = 'Sent',
            Portal_Registration_Status__c = 'Invited'
        );
        insert member;

        Map<Id, Id> userIdByContactId = new Map<Id, Id>{
            contactRecord.Id => UserInfo.getUserId()
        };

        Test.startTest();
        AdashePortalUserMemberLinkService.linkUsersToMembers(userIdByContactId);
        Test.stopTest();

        Member__c linkedMember = [
            SELECT User__c, Portal_Registration_Status__c
            FROM Member__c
            WHERE Id = :member.Id
        ];
        System.assertEquals(UserInfo.getUserId(), linkedMember.User__c);
        System.assertEquals('Registered', linkedMember.Portal_Registration_Status__c);
    }

    @IsTest
    static void doesNotLinkWhenContactHasMultipleMemberRecords() {
        Contact contactRecord = new Contact(LastName = 'Duplicate Applicant');
        insert contactRecord;

        insert new List<Member__c>{
            new Member__c(Name = 'Duplicate One', Contact__c = contactRecord.Id),
            new Member__c(Name = 'Duplicate Two', Contact__c = contactRecord.Id)
        };

        AdashePortalUserMemberLinkService.linkUsersToMembers(
            new Map<Id, Id>{ contactRecord.Id => UserInfo.getUserId() }
        );

        System.assertEquals(0, [
            SELECT COUNT()
            FROM Member__c
            WHERE Contact__c = :contactRecord.Id
              AND User__c != null
        ]);
    }
}