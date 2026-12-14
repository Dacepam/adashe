@IsTest
private class GmailApiEmailServiceTest {
    private class GmailSuccessMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest request) {
            System.assertEquals('POST', request.getMethod());
            System.assertEquals(
                'callout:AdasheGmailAPI/gmail/v1/users/me/messages/send',
                request.getEndpoint()
            );
            System.assertEquals('application/json; charset=UTF-8',
                request.getHeader('Content-Type'));
            Map<String, Object> payload =
                (Map<String, Object>) JSON.deserializeUntyped(request.getBody());
            System.assertNotEquals(null, payload.get('raw'));
            HttpResponse response = new HttpResponse();
            response.setStatusCode(200);
            response.setBody('{"id":"gmail-message-123","threadId":"gmail-thread-456"}');
            return response;
        }
    }

    private class GmailFailureMock implements HttpCalloutMock {
        public HTTPResponse respond(HTTPRequest request) {
            HttpResponse response = new HttpResponse();
            response.setStatusCode(403);
            response.setBody('{"error":{"message":"Insufficient Permission"}}');
            return response;
        }
    }

    @IsTest
    static void sendsEmailAndReturnsGmailMessageId() {
        Test.setMock(HttpCalloutMock.class, new GmailSuccessMock());
        Test.startTest();
        GmailApiEmailService.EmailResult result = GmailApiEmailService.sendEmail(
            'member@example.test', 'Adashe invitation', 'Hello member'
        );
        Test.stopTest();
        System.assertEquals('gmail-message-123', result.messageId);
        System.assertEquals('gmail-thread-456', result.threadId);
        System.assertEquals(200, result.httpStatus);
    }

    @IsTest
    static void reportsGmailApiFailure() {
        Test.setMock(HttpCalloutMock.class, new GmailFailureMock());
        Boolean failed = false;
        try {
            GmailApiEmailService.sendEmail('member@example.test', 'Subject', 'Body');
        } catch (CalloutException ex) {
            failed = ex.getMessage().contains('HTTP 403');
        }
        System.assertEquals(true, failed);
    }

    @IsTest
    static void rejectsMissingEmailArguments() {
        Boolean failed = false;
        try {
            GmailApiEmailService.sendEmail('', 'Subject', 'Body');
        } catch (CalloutException ex) {
            failed = true;
        }
        System.assertEquals(true, failed);
    }

    @IsTest
    static void queueableRecordsSuccessfulDelivery() {
        Member__c member = new Member__c(
            Name = 'Gmail Queue Test Member',
            Email__c = 'queue.member@example.test'
        );
        insert member;
        Member_Invitation__c invitation = new Member_Invitation__c(
            Member__c = member.Id,
            Email__c = 'queue.member@example.test',
            Token_Hash__c = AdasheMemberInvitationService.hashToken('test-token'),
            Expires_At__c = System.now().addDays(7),
            Status__c = 'Pending',
            Email_Delivery_Status__c = 'Queued'
        );
        insert invitation;

        Test.setMock(HttpCalloutMock.class, new GmailSuccessMock());
        Test.startTest();
        System.enqueueJob(new GmailApiEmailQueueable(
            invitation.Id, invitation.Email__c, 'Adashe invitation', 'Hello member'
        ));
        Test.stopTest();

        Member_Invitation__c updatedInvitation = [
            SELECT Email_Delivery_Status__c, Gmail_Message_Id__c,
                   Email_Sent_At__c, Email_Delivery_Error__c
            FROM Member_Invitation__c WHERE Id = :invitation.Id
        ];
        System.assertEquals('Sent', updatedInvitation.Email_Delivery_Status__c);
        System.assertEquals('gmail-message-123', updatedInvitation.Gmail_Message_Id__c);
        System.assertNotEquals(null, updatedInvitation.Email_Sent_At__c);
        System.assertEquals(null, updatedInvitation.Email_Delivery_Error__c);
    }

    @IsTest
    static void queueableRecordsFailedDelivery() {
        Member__c member = new Member__c(
            Name = 'Gmail Queue Failure Member',
            Email__c = 'queue.failure@example.test'
        );
        insert member;
        Member_Invitation__c invitation = new Member_Invitation__c(
            Member__c = member.Id,
            Email__c = 'queue.failure@example.test',
            Token_Hash__c = AdasheMemberInvitationService.hashToken('failure-token'),
            Expires_At__c = System.now().addDays(7),
            Status__c = 'Pending',
            Email_Delivery_Status__c = 'Queued'
        );
        insert invitation;

        Test.setMock(HttpCalloutMock.class, new GmailFailureMock());
        Test.startTest();
        System.enqueueJob(new GmailApiEmailQueueable(
            invitation.Id, invitation.Email__c, 'Adashe invitation', 'Hello member'
        ));
        Test.stopTest();

        Member_Invitation__c updatedInvitation = [
            SELECT Email_Delivery_Status__c, Email_Delivery_Error__c
            FROM Member_Invitation__c WHERE Id = :invitation.Id
        ];
        System.assertEquals('Failed', updatedInvitation.Email_Delivery_Status__c);
        System.assert(updatedInvitation.Email_Delivery_Error__c.contains('HTTP 403'));
    }

    @IsTest
    static void revokedInvitationIsNotEmailed() {
        Member__c member = new Member__c(
            Name = 'Revoked Gmail Queue Member',
            Email__c = 'revoked@example.test'
        );
        insert member;
        Member_Invitation__c invitation = new Member_Invitation__c(
            Member__c = member.Id,
            Email__c = 'revoked@example.test',
            Token_Hash__c = AdasheMemberInvitationService.hashToken('revoked-token'),
            Expires_At__c = System.now().addDays(7),
            Status__c = 'Revoked',
            Email_Delivery_Status__c = 'Queued'
        );
        insert invitation;

        Test.setMock(HttpCalloutMock.class, new GmailSuccessMock());
        Test.startTest();
        System.enqueueJob(new GmailApiEmailQueueable(
            invitation.Id, invitation.Email__c, 'Adashe invitation', 'Hello member'
        ));
        Test.stopTest();

        Member_Invitation__c unchanged = [
            SELECT Email_Delivery_Status__c, Gmail_Message_Id__c
            FROM Member_Invitation__c WHERE Id = :invitation.Id
        ];
        System.assertEquals('Queued', unchanged.Email_Delivery_Status__c);
        System.assertEquals(null, unchanged.Gmail_Message_Id__c);
    }
}