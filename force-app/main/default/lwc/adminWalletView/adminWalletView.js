import { LightningElement, wire } from 'lwc';
import getAdminWallets from '@salesforce/apex/WalletController.getAdminWallets';
import getEntriesForWallet from '@salesforce/apex/WalletController.getEntriesForWallet';

const WALLET_COLUMNS = [
    { label: 'Wallet', fieldName: 'Name', type: 'text' },
    { label: 'Member', fieldName: 'memberName', type: 'text' },
    { label: 'Balance Snapshot', fieldName: 'Balance__c', type: 'currency' },
    { label: 'Status', fieldName: 'Status__c', type: 'text' }
];

const ENTRY_COLUMNS = [
    { label: 'Date', fieldName: 'CreatedDate', type: 'date' },
    { label: 'Type', fieldName: 'Entry_Type__c', type: 'text' },
    { label: 'Category', fieldName: 'Category__c', type: 'text' },
    { label: 'Amount', fieldName: 'Amount__c', type: 'currency' },
    { label: 'Balance After', fieldName: 'Balance_After__c', type: 'currency' },
    { label: 'Reference', fieldName: 'Reference__c', type: 'text' }
];

export default class AdminWalletView extends LightningElement {
    wallets = [];
    entries = [];
    selectedWalletId;
    error;
    walletColumns = WALLET_COLUMNS;
    entryColumns = ENTRY_COLUMNS;

    @wire(getAdminWallets)
    wiredWallets({ data, error }) {
        if (data) {
            this.wallets = data.map(wallet => ({
                ...wallet,
                memberName: wallet.Member__r?.Name || 'Unknown'
            }));
            this.error = undefined;
        } else if (error) {
            this.error = error;
        }
    }

    async handleWalletSelection(event) {
        const selectedRows = event.detail.selectedRows;

        if (!selectedRows.length) {
            this.selectedWalletId = undefined;
            this.entries = [];
            return;
        }

        this.selectedWalletId = selectedRows[0].Id;

        try {
            this.entries = await getEntriesForWallet({
                walletId: this.selectedWalletId
            });
            this.error = undefined;
        } catch (error) {
            this.error = error;
        }
    }

    get hasWallets() {
        return this.wallets.length > 0;
    }

    get hasEntries() {
        return this.entries.length > 0;
    }

    get errorMessage() {
        return this.error?.body?.message || this.error?.message || '';
    }
}
