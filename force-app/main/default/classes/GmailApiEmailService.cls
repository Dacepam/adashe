public with sharing class GmailApiEmailService {
    public class EmailResult {
        public String messageId;
        public String threadId;
        public Integer httpStatus;
    }

    public static EmailResult sendEmail(String recipient, String subject, String body) {
        if (String.isBlank(recipient) || String.isBlank(subject) || body == null) {
            throw new CalloutException('Recipient, subject, and message body are required.');
        }
        if (recipient.contains('\r') || recipient.contains('\n')) {
            throw new CalloutException('The recipient address is invalid.');
        }

        String mimeMessage =
            'To: ' + recipient.trim() + '\r\n' +
            'Subject: ' + encodeHeader(subject) + '\r\n' +
            'MIME-Version: 1.0\r\n' +
            'Content-Type: text/plain; charset=UTF-8\r\n' +
            'Content-Transfer-Encoding: 8bit\r\n' +
            '\r\n' + body;

        String rawMessage = EncodingUtil.base64Encode(Blob.valueOf(mimeMessage))
            .replace('+', '-')
            .replace('/', '_')
            .replace('=', '');

        HttpRequest request = new HttpRequest();
        request.setEndpoint('callout:AdasheGmailAPI/gmail/v1/users/me/messages/send');
        request.setMethod('POST');
        request.setHeader('Content-Type', 'application/json; charset=UTF-8');
        request.setHeader('Accept', 'application/json');
        request.setTimeout(20000);
        request.setBody(JSON.serialize(new Map<String, Object>{ 'raw' => rawMessage }));

        HttpResponse response = new Http().send(request);
        Integer statusCode = response.getStatusCode();
        if (statusCode < 200 || statusCode >= 300) {
            String detail = response.getBody();
            if (String.isBlank(detail)) detail = response.getStatus();
            throw new CalloutException(
                'Gmail API rejected the email (HTTP ' + statusCode + '): ' + detail
            );
        }

        Map<String, Object> responseData =
            (Map<String, Object>) JSON.deserializeUntyped(response.getBody());
        EmailResult result = new EmailResult();
        result.messageId = (String) responseData.get('id');
        result.threadId = (String) responseData.get('threadId');
        result.httpStatus = statusCode;
        if (String.isBlank(result.messageId)) {
            throw new CalloutException('Gmail accepted the request but did not return a message ID.');
        }
        return result;
    }

    private static String encodeHeader(String value) {
        String encoded = EncodingUtil.base64Encode(Blob.valueOf(value));
        return '=?UTF-8?B?' + encoded + '?=';
    }
}