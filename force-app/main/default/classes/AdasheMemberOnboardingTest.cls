@IsTest
private class AdasheMemberOnboardingTest {
    @IsTest
    static void tokenIsRandomUrlSafeAndHashed() {
        String first = AdasheMemberInvitationService.generateToken();
        String second = AdasheMemberInvitationService.generateToken();
        System.assertNotEquals(first, second);
        System.assert(first.length() >= 40);
        System.assert(!first.contains('+'));
        System.assert(!first.contains('/'));
        System.assert(!first.contains('='));
        String digest = AdasheMemberInvitationService.hashToken(first);
        System.assertEquals(64, digest.length());
        System.assertNotEquals(first, digest);
        System.assertEquals(digest, AdasheMemberInvitationService.hashToken(first));
    }

    @IsTest
    static void registrationRejectsMissingInvitation() {
        try {
            AdasheMemberOnboardingController.validateInvitation(null);
            System.assert(false, 'A blank invitation must be rejected.');
        } catch (AuraHandledException expected) {
            System.assert(expected.getMessage().contains('invitation'));
        }

        try {
            AdasheMemberOnboardingController.registerMember(
                'not-a-real-token', 'Test', 'Member',
                'member@example.test', 'LongPassword!123', 'LongPassword!123'
            );
            System.assert(false, 'An unknown token must be rejected.');
        } catch (AuraHandledException expected) {
            System.assert(expected.getMessage().contains('invalid'));
        }
    }

    @IsTest
    static void registrationRejectsPasswordMismatchBeforeProvisioning() {
        try {
            AdasheMemberOnboardingController.registerMember(
                'any-token', 'Test', 'Member',
                'member@example.test', 'LongPassword!123', 'DifferentPassword!123'
            );
            System.assert(false, 'Mismatched passwords must be rejected.');
        } catch (AuraHandledException expected) {
            System.assert(expected.getMessage().contains('passwords'));
        }
    }

    @IsTest
    static void invitationIssuanceRequiresPlatformPermission() {
        Member__c member = new Member__c(
            Name = 'Invitation Test Member',
            Email__c = 'invite@example.test'
        );
        insert member;

        Profile standardProfile = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];
        User ordinaryUser = new User(
            ProfileId = standardProfile.Id,
            Username = 'onboarding-test-' + Test.getRunId() + '@example.test',
            Email = 'ordinary@example.test',
            LastName = 'Ordinary',
            Alias = 'ordinary',
            TimeZoneSidKey = 'Africa/Lagos',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert ordinaryUser;
        System.runAs(ordinaryUser) {
            try {
                AdasheMemberInvitationService.inviteMember(member.Id);
                System.assert(false, 'A non-platform-admin must not issue invitations.');
            } catch (AuraHandledException expected) {
                System.assert(expected.getMessage().contains('platform administrator'));
            }
        }
    }
}