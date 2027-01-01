import { LightningElement } from 'lwc';
import communityBasePath from '@salesforce/community/basePath';
import adasheLogo from '@salesforce/resourceUrl/AdasheFooterLogo';

export default class AdasheFooter extends LightningElement {
    logoUrl = adasheLogo;

    get siteBasePath() {
        return (communityBasePath || '').replace(/\/$/, '');
    }

    get homeUrl() {
        return `${this.siteBasePath}/`;
    }

    get loginUrl() {
        return `${this.siteBasePath}/login`;
    }

    get registerUrl() {
        return `${this.siteBasePath}/register`;
    }

    get currentYear() {
        return new Date().getFullYear();
    }
}
