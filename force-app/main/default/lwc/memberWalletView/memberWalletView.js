import { LightningElement, wire } from 'lwc';
import getMyWallet from '@salesforce/apex/WalletController.getMyWallet';
import getMyEntries from '@salesforce/apex/WalletController.getMyEntries';
import getCurrentBalance from '@salesforce/apex/WalletController.getCurrentBalance';
import { refreshApex } from '@salesforce/apex';

const COLUMNS = [
    { label: 'Date', fieldName: 'CreatedDate', type: 'date',
      typeAttributes: { year: 'numeric', month: 'short', day: '2-digit' } },
    { label: 'Type', fieldName: 'Entry_Type__c', type: 'text' },
    { label: 'Category', fieldName: 'Category__c', type: 'text' },
    { label: 'Amount', fieldName: 'Amount__c', type: 'currency' },
    { label: 'Balance After', fieldName: 'Balance_After__c', type: 'currency' },
    { label: 'Reference', fieldName: 'Reference__c', type: 'text' }
];

export default class MemberWalletView extends LightningElement {
    wallet;
    entries = [];
    balance = 0;
    error;
    columns = COLUMNS;
    wiredWalletResult;
    wiredEntriesResult;

    @wire(getMyWallet)
    wiredWallet(result) {
        this.wiredWalletResult = result;
        if (result.data) {
            this.wallet = result.data;
            this.error = undefined;
        } else if (result.error) {
            this.error = result.error;
        }
    }

    @wire(getMyEntries)
    wiredEntries(result) {
        this.wiredEntriesResult = result;
        if (result.data) {
            this.entries = result.data;
        } else if (result.error) {
            this.error = result.error;
        }
    }

    connectedCallback() {
        this.loadBalance();
    }

    async loadBalance() {
        try {
            this.balance = await getCurrentBalance();
        } catch (error) {
            this.error = error;
        }
    }

    async handleRefresh() {
        await Promise.all([
            refreshApex(this.wiredWalletResult),
            refreshApex(this.wiredEntriesResult)
        ]);
        await this.loadBalance();
    }

    get hasWallet() {
        return Boolean(this.wallet);
    }

    get hasEntries() {
        return this.entries && this.entries.length > 0;
    }

    get errorMessage() {
        return this.error?.body?.message || this.error?.message || '';
    }
}
