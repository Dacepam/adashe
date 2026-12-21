@IsTest
private class AdasheMemberInvitationSecurityTest {
    private class Fixture {
        User firstAdmin;
        User secondAdmin;
        Savings_Group__c firstGroup;
        Savings_Group__c secondGroup;
        Member__c firstMember;
        Member__c secondMember;
    }

    private static User makePlatformAdmin(String suffix) {
        Profile profileRecord = [
            SELECT Id FROM Profile WHERE UserType = 'Standard' LIMIT 1
        ];
        String token = suffix + '.' + System.now().getTime() + '.' +
            Crypto.getRandomInteger() + '@example.org';
        User userRecord = new User(
            Alias = suffix.left(8),
            Email = token,
            EmailEncodingKey = 'UTF-8',
            LastName = suffix,
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            ProfileId = profileRecord.Id,
            Username = token
        );
        insert userRecord;
        PermissionSet permissionRecord = [
            SELECT Id FROM PermissionSet
            WHERE Name = 'Adashe_Platform_Admin' LIMIT 1
        ];
        insert new PermissionSetAssignment(
            AssigneeId = userRecord.Id,
            PermissionSetId = permissionRecord.Id
        );
        return userRecord;
    }

    private static Fixture createFixture() {
        Fixture result = new Fixture();
        result.firstAdmin = makePlatformAdmin('invitea');
        result.secondAdmin = makePlatformAdmin('inviteb');
        result.firstGroup = new Savings_Group__c(
            Name = 'Invitation Scope A',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 1000,
            Frequency__c = 'Monthly',
            Platform_Administrator__c = result.firstAdmin.Id
        );
        result.secondGroup = new Savings_Group__c(
            Name = 'Invitation Scope B',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 1000,
            Frequency__c = 'Monthly',
            Platform_Administrator__c = result.secondAdmin.Id
        );
        result.firstMember = new Member__c(
            Name = 'Invitation Member A',
            Email__c = 'invite-a@example.org'
        );
        result.secondMember = new Member__c(
            Name = 'Invitation Member B',
            Email__c = 'invite-b@example.org'
        );
        User staffOwner = [SELECT Id FROM User WHERE Id = :UserInfo.getUserId()];
        System.runAs(staffOwner) {
            insert new List<Savings_Group__c>{ result.firstGroup, result.secondGroup };
            insert new List<Member__c>{ result.firstMember, result.secondMember };
            insert new List<Membership__c>{
                new Membership__c(
                    Member__c = result.firstMember.Id,
                    Savings_Group__c = result.firstGroup.Id,
                    Status__c = 'Active',
                    Join_Date__c = Date.today()
                ),
                new Membership__c(
                    Member__c = result.secondMember.Id,
                    Savings_Group__c = result.secondGroup.Id,
                    Status__c = 'Active',
                    Join_Date__c = Date.today()
                )
            };
        }
        return result;
    }

    @IsTest
    static void invitationIssueAndRevocationAreGroupScoped() {
        Fixture data = createFixture();
        AdasheMemberInvitationService.suppressEmailQueueableForTest = true;
        AdasheMemberInvitationService.testPortalBaseUrl = 'https://portal.adashe.test';

        AdasheMemberInvitationService.InvitationResult invitation;
        System.runAs(data.firstAdmin) {
            invitation = AdasheMemberInvitationService.inviteMember(
                data.firstMember.Id
            );
        }
        System.assertNotEquals(null, invitation.invitationId);

        System.runAs(data.secondAdmin) {
            Boolean deniedIssue = false;
            try {
                AdasheMemberInvitationService.inviteMember(data.firstMember.Id);
            } catch (AuraHandledException expected) {
                deniedIssue = true;
            }
            System.assertEquals(true, deniedIssue);

            Boolean deniedRevoke = false;
            try {
                AdasheMemberInvitationService.revokeInvitation(
                    invitation.invitationId
                );
            } catch (AuraHandledException expected) {
                deniedRevoke = true;
            }
            System.assertEquals(true, deniedRevoke);
        }

        System.runAs(data.firstAdmin) {
            AdasheMemberInvitationService.revokeInvitation(
                invitation.invitationId
            );
        }
        System.assertEquals(
            'Revoked',
            [SELECT Status__c FROM Member_Invitation__c
             WHERE Id = :invitation.invitationId].Status__c
        );
    }

    @IsTest
    static void unassignedAdministratorCannotUseGroupInvitationEndpoint() {
        Fixture data = createFixture();
        AdasheMemberInvitationService.suppressEmailQueueableForTest = true;
        AdasheMemberInvitationService.testPortalBaseUrl = 'https://portal.adashe.test';

        System.runAs(data.secondAdmin) {
            Boolean denied = false;
            try {
                AdasheMemberInvitationService.inviteMemberForGroup(
                    data.firstMember.Id, data.firstGroup.Id
                );
            } catch (AuraHandledException expected) {
                denied = true;
            }
            System.assertEquals(true, denied);
        }
    }
}