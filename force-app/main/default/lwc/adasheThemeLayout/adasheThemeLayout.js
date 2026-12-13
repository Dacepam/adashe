import { LightningElement } from 'lwc';
import isGuestUser from '@salesforce/user/isGuest';
import hasPlatformAdmin from '@salesforce/customPermission/Adashe_Platform_Admin';

/**
 * @slot header
 * @slot footer
 */
export default class AdasheThemeLayout extends LightningElement {
    isGuest = isGuestUser;
    hasAdminAccess = hasPlatformAdmin;
    showProfileMenu = false;

    get isAuthenticated() {
        return !this.isGuest;
    }

    get profileMenuExpanded() {
        return this.showProfileMenu ? 'true' : 'false';
    }

    toggleProfileMenu() {
        this.showProfileMenu = !this.showProfileMenu;
    }

    closeProfileMenu() {
        this.showProfileMenu = false;
    }
}