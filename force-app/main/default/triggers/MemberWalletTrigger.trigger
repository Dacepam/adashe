trigger MemberWalletTrigger on Member__c (after insert) {
    WalletService.createWallets(Trigger.new);
}
