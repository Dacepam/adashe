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
            Email__c = contactRecord.Email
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

    @IsTest
    static void userInsertTriggerLinksPortalUserToExistingMember() {
        UserRole accountOwnerRole = new UserRole(
            Name = 'Adashe Portal Account Owner',
            DeveloperName = 'Adashe_Portal_Account_Owner'
        );

        Profile adminProfile = [
            SELECT Id
            FROM Profile
            WHERE Name = 'System Administrator'
            LIMIT 1
        ];

        User accountOwner;

        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert accountOwnerRole;

            accountOwner = new User(
                Alias = 'acowner',
                Email = 'adashe.account.owner@example.test',
                EmailEncodingKey = 'UTF-8',
                LastName = 'Account Owner',
                LanguageLocaleKey = 'en_US',
                LocaleSidKey = 'en_US',
                TimeZoneSidKey = 'Africa/Lagos',
                Username = 'adashe.account.owner.' + DateTime.now().getTime() + '@example.test',
                ProfileId = adminProfile.Id,
                UserRoleId = accountOwnerRole.Id
            );
            insert accountOwner;
        }

        Account accountRecord = new Account(
            Name = 'Portal Registration Test',
            OwnerId = accountOwner.Id
        );
        insert accountRecord;

        Contact contactRecord = new Contact(
            FirstName = 'Portal',
            LastName = 'Trigger Applicant',
            Email = 'portal.trigger.applicant@example.test',
            AccountId = accountRecord.Id
        );
        insert contactRecord;

        Member__c member = new Member__c(
            Name = 'Portal Trigger Applicant',
            Contact__c = contactRecord.Id,
            Email__c = contactRecord.Email
        );
        insert member;

        Profile portalProfile = [
            SELECT Id
            FROM Profile
            WHERE Name = 'Adashe Member Portal'
            LIMIT 1
        ];
        User portalUser = new User(
            Alias = 'portal',
            Email = contactRecord.Email,
            EmailEncodingKey = 'UTF-8',
            LastName = 'Trigger Applicant',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            Username = 'adashe.portal.' + DateTime.now().getTime() + '@example.test',
            ProfileId = portalProfile.Id,
            ContactId = contactRecord.Id
        );

        Test.startTest();
        System.runAs(accountOwner) {
            insert portalUser;
        }
        Test.stopTest();

        Member__c linkedMember = [
            SELECT User__c, Portal_Registration_Status__c
            FROM Member__c
            WHERE Id = :member.Id
        ];
        System.assertEquals(portalUser.Id, linkedMember.User__c);
        System.assertEquals('Registered', linkedMember.Portal_Registration_Status__c);
    }
}