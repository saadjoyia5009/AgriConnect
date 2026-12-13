# COMSATS University Islamabad, Sahiwal Campus

<div align="center">

### Department of Computer Science

# Project Proposal
## (SCOPE DOCUMENT)
### for

# AgriConnect
### Version 2.0

**By:**
* **M. Abdullah** — FA23-BSE-072
* **M. Ghous** — FA23-BSE-118
* **M. Saad** — FA23-BSE-135

**Supervisor:**
**Ms. Hafsa Saleem**

---

### Bachelor of Science in Computer Science (2023–2027)

</div>

---

## SCOPE DOCUMENT REVISION HISTORY

| No. | Comment | Action |
| :---: | :--- | :--- |
| **1.0** | Initial Scope Proposal Draft (Theoretical baseline and proposed feature set). | Approved Version 1.0 baseline documentation. |
| **2.0** | Comprehensive document revision to reflect the actual implemented AgriConnect architecture and system capabilities. Key updates include: (1) Scope refinement focusing exclusively on core commercial trading and eliminating unfeasible visual diagnostic proposals; (2) Redefining the AI pricing component as the **AI Fair Price Advisor**, focusing on market-based price estimation and advisory using mandi trends, historical prices, location, and crop type without unrealistic guarantees; (3) Detailed documentation of the core **Inquiry & Offer negotiation workflow** (buyer inquiry submission, offered price, farmer accept/reject mechanism); (4) Integration of the **Direct Communication & In-App Chat Module** replacing external contact channels; (5) Documentation of the **Weather Forecast Module** powered by OpenWeatherMap API; (6) Addition of the **Voice Assistant / Speech-to-Text Module** for enhanced accessibility; (7) Updating the Crop Management module to document device GPS and interactive map-based farm location selection; (8) Addition of the **Customer Support Module** with ticketing and tracking; (9) Upgrading the **Admin Module** from an optional future concept to a fully implemented administrative dashboard and moderation system; (10) Correcting cloud media storage to **Cloudinary**; (11) Updating the technical stack to reflect **PostgreSQL on Supabase**, backend deployment on **Render**, and cross-platform **Flutter** frontend; (12) Updating Agile methodology and team task divisions to reflect actual development work performed. | Revised and Approved Version 2.0 for Final Year Project Evaluation and Defense. |

<br>

**Supervisor Signature:** ____________________________________ &nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp;&nbsp; **Date:** ____________________

---

## Table of Contents

* **1. Introduction**
* **2. Problem Statement**
* **3. Problem Solution for Proposed System**
* **4. Related System Analysis / Literature Review**
* **5. Advantages / Benefits of Proposed System**
* **6. Scope**
  * 6.1 User & Authentication Management
  * 6.2 Crop Listing & Digital Management
  * 6.3 Marketplace Discovery, Search & Filtering
  * 6.4 Inquiry & Offer Negotiation System
  * 6.5 Direct In-App Communication & Chat
  * 6.6 Real-Time Push Notifications
  * 6.7 AI Fair Price Advisor
  * 6.8 Agricultural Weather Information
  * 6.9 Voice-Assisted Accessibility
  * 6.10 Geolocation & Map-Based Location Services
  * 6.11 Customer Support Helpdesk
  * 6.12 Administration & Marketplace Governance
  * 6.13 Multi-Language Localization & Adaptive UI
* **7. Modules**
  * Module 1: Authentication & Role Management Module
  * Module 2: User Profile Module
  * Module 3: Crop Management Module
  * Module 4: Browse & Search Module
  * Module 5: Inquiry & Offer Negotiation Module
  * Module 6: Direct Communication & In-App Chat Module
  * Module 7: Notification Module
  * Module 8: AI Fair Price Advisor Module
  * Module 9: Weather Forecast Module
  * Module 10: Voice Assistant & Speech Recognition Module
  * Module 11: Customer Support Module
  * Module 12: Admin Management & Platform Moderation Module
* **8. System Limitations / Constraints**
* **9. Software Process Methodology**
* **10. Tools and Technologies**
* **11. Project Stakeholders and Roles**
* **12. Team Members Individual Tasks / Work Division**
* **13. Data Gathering Approach**
* **14. Concepts**
  * Concept 1: RESTful Web APIs & Mobile-Backend Architecture
  * Concept 2: Authentication & Role-Based Access Control (JWT)
  * Concept 3: Relational Database Management (PostgreSQL & Supabase)
  * Concept 4: Mobile UI/UX Design & Multi-Language Localization
  * Concept 5: Push Notifications (Firebase Cloud Messaging - FCM)
  * Concept 6: Cloud-Based Media Storage & Delivery (Cloudinary)
  * Concept 7: Artificial Intelligence & Market Price Advisory
  * Concept 8: Geolocation Services & Map-Based Location Selection
  * Concept 9: Agricultural Weather Information Services
  * Concept 10: Speech Recognition & Voice Interaction
* **15. Gantt Chart**
* **16. System Interface Mockups**
* **17. Conclusion**
* **18. References**
* **19. Plagiarism Report**

---

## List of Figures

* **Figure 1:** AgriConnect Project Development Gantt Chart
* **Figure 2:** Splash & Onboarding Screens
* **Figure 3:** Login Screen
* **Figure 4:** Signup & Role Selection Screen
* **Figure 5:** Farmer Dashboard Screen
* **Figure 6:** Buyer Marketplace Browse Screen
* **Figure 7:** Crop Upload & Location Selection Screen
* **Figure 8:** Real-Time Notification Screen
* **Figure 9:** User Profile & Settings Screen

---

## List of Tables

* **Table 1:** Related System Analysis with Proposed Project Solution
* **Table 2:** Tools and Technologies Used in AgriConnect System
* **Table 3:** Project Stakeholders and their Roles
* **Table 4:** Team Members Individual Tasks / Work Division

---

### Project Category:

```
[ ] A - Desktop Application / Information System
[ ] B - Web Application / Web Application based Information System
[ ] C - Problem Solving and Artificial Intelligence
[ ] D - Simulation and Modeling
[X] E - Smartphone Application
[ ] F - Smartphone Game
[ ] G - Networks
[ ] H - Image Processing
[ ] Other (specify category)
```

---

## Abstract

AgriConnect is a mobile-first digital agricultural marketplace designed to modernize and transform the agricultural trading ecosystem in Pakistan by creating a direct, transparent, and efficient connection between smallholder farmers and prospective buyers. In the traditional agricultural supply chain, multi-layered networks of intermediaries and commission agents (arthees) extract significant profit margins, diminish farmers' earnings, inflate end-consumer costs, and perpetuate severe information asymmetry regarding prevailing market prices. AgriConnect resolves these systemic challenges by offering an integrated mobile platform where farmers can list agricultural produce with detailed attributes—including crop name, category, quantity, unit, asking price, harvest date, quality badges, high-resolution crop photos, and precise GPS- or map-verified farm locations—while buyers can seamlessly browse, search, filter, and review verified crop listings.

Unlike conventional e-commerce or generic classified platforms, AgriConnect incorporates a domain-specific **Inquiry & Offer Negotiation System** that mirrors authentic agricultural commercial interactions: buyers submit structured purchase inquiries with requested quantities and proposed unit prices, allowing farmers to review, accept, or reject offers. Following mutual acceptance, the platform initiates a direct, secure **In-App Chat** thread enabling real-time negotiation and logistics coordination without reliance on unmonitored external phone calls or emails. To address market price opacity, AgriConnect implements an **AI Fair Price Advisor** that evaluates historical market records, mandi trends, geographic locations, and crop varieties to deliver estimated price ranges, 30-day market benchmarks, confidence metrics, and intelligent selling recommendations, thereby assisting farmers in establishing competitive asking prices without unrealistic guarantees.

To further empower rural producers, AgriConnect integrates supporting agricultural utilities, including localized real-time weather conditions and forecasts via the **OpenWeatherMap API**, a hands-free **Voice Assistant** powered by speech-to-text processing for farmers with limited literacy, bilingual localization (English and Urdu), dynamic theme customization (Light and Dark modes), and an in-app **Customer Support** helpdesk. The platform is managed through a comprehensive **Admin Portal** providing operational metrics, listing moderation, and dispute resolution. AgriConnect is built on a modern, decoupled full-stack architecture leveraging **Flutter** for cross-platform mobile delivery, **Django REST Framework** hosted on **Render** for backend API services, **PostgreSQL hosted on Supabase** for relational data integrity, **Cloudinary** for scalable cloud media storage, and **Firebase Cloud Messaging (FCM)** for instant push notifications. By uniting digital commerce, market price intelligence, direct communication, and accessible design, AgriConnect establishes a transparent, equitable, and sustainable agricultural marketplace for Pakistan.

---

## 1. Introduction

Agriculture constitutes the foundational backbone of Pakistan's economy, contributing over 22% to the national Gross Domestic Product (GDP) and employing approximately 37% of the national labor force [1]. Despite its economic centrality, the traditional agricultural marketing system remains burdened by structural inefficiencies, widespread price opacity, and an excessive reliance on intermediaries. Smallholder farmers—who cultivate the vast majority of agricultural land in Pakistan—routinely face substantial barriers when marketing their harvested crops. They are typically forced to sell their produce at local grain markets (mandis) through commission agents, commonly known as *arthees*, under conditions characterized by delayed payments, arbitrary deductions, and limited awareness of market price trends in larger urban centers [2].

With rapid advancements in mobile broadband infrastructure and smartphone penetration across rural Pakistan, digital information systems present an unprecedented opportunity to restructure agricultural commerce. AgriConnect is engineered as an intelligent, mobile-first agricultural trading ecosystem that directly links agricultural producers with commercial buyers, food processors, wholesale merchants, and institutional consumers. By providing a centralized digital marketplace, the platform enables farmers to publish detailed crop listings, manage inventory, and present produce to a nationwide audience without surrendering control or profits to intermediaries.

To ensure that the digital transition is practical and effective for rural users, AgriConnect departs from generic retail paradigms by incorporating core agricultural mechanisms. The system implements a formal, transparent **Inquiry & Offer Negotiation Workflow**, allowing buyers to tender proposed purchasing prices and quantities which farmers can independently evaluate, accept, or reject. Accepted negotiations transition immediately into direct, in-app messaging, providing a documented, secure communication channel. Furthermore, to address severe price disparity across regional mandis, AgriConnect integrates an **AI Fair Price Advisor**. This intelligent module analyzes historical market data, seasonal demand variations, and regional mandi benchmarks to deliver estimated market guidance, confidence indicators, and contextual recommendations that assist farmers in setting fair, competitive prices.

Complementing its core trading capabilities, AgriConnect incorporates critical agricultural support utilities, including real-time weather forecasts powered by the **OpenWeatherMap API**, an intuitive **Voice Assistant** utilizing on-device speech-to-text technology to overcome literacy constraints, comprehensive bilingual language support (English and Urdu), dedicated in-app customer support, and robust administrative oversight. Developed through a robust full-stack architecture comprising Flutter, Django REST Framework, Supabase PostgreSQL, and Cloudinary, AgriConnect provides a practical, scalable, and inclusive technological foundation for modern agricultural trading in Pakistan.

---

## 2. Problem Statement

Farmers across Pakistan confront persistent economic and operational bottlenecks that severely restrict their earning capacity, undermine agricultural productivity, and impede rural development. The primary challenges addressed by AgriConnect include:

1. **Heavy Dependency on Multi-Tiered Intermediaries:** The prevailing agricultural supply chain requires smallholder farmers to sell through commission agents, local aggregators, and wholesale brokers. These intermediaries extract excessive commission percentages and transaction fees, drastically reducing farmers' profit margins while significantly inflating prices for downstream buyers and end consumers [2].
2. **Lack of Market Price Transparency and Pricing Intelligence:** Rural farmers frequently suffer from acute information asymmetry. Because current and historical mandi prices are not easily accessible in rural areas, farmers are unable to assess the fair economic value of their harvest. Consequently, they often succumb to distress selling at arbitrary rates dictated by local buyers, resulting in substantial financial losses.
3. **Absence of Structured Digital Negotiation Channels:** Mainstream classified platforms treat transactions as unstructured, static advertisements, requiring parties to negotiate through untracked phone calls or external messaging apps. This lack of a formal price inquiry and offer mechanism leads to uncoordinated bargaining, communication breakdowns, and uncommitted buyers.
4. **Lack of Direct Farmer-Buyer Communication:** Traditional markets prevent direct contact between actual agricultural producers and commercial buyers (such as flour mills, textile processors, grocery retail chains, and exporters). This barrier restricts farmers' market reach to their immediate geographic vicinity and deprives buyers of traceability regarding crop origin and harvest conditions.
5. **Fragmented Agricultural Decision Support:** Farmers lack unified access to essential supporting information—such as hyper-local weather forecasts and market trends—within a single workflow. Operating without reliable meteorological data often leads to harvest spoilage during unseasonal rains or transit delays.
6. **Digital Literacy and Usability Barriers:** Existing e-commerce applications are predominantly engineered for urban, tech-literate consumers. Complex navigation flows, text-heavy interfaces, and lack of voice-assisted interaction or native Urdu localization deter smallholder farmers from adopting digital agricultural tools.

---

## 3. Problem Solution for Proposed System

AgriConnect resolves these systemic challenges by delivering a tailored, end-to-end mobile agricultural marketplace engineered specifically for the operational realities of Pakistan's agricultural sector. The system replaces intermediary-driven exploitation with a transparent, direct trading ecosystem comprising the following integrated solutions:

* **Direct Farmer-to-Buyer Marketplace:** AgriConnect establishes a centralized mobile platform where verified farmers publish listings with comprehensive crop parameters—including crop title, agricultural category (grains, pulses, vegetables, fruits, cash crops), quantity, unit of measurement (kg, maund, ton), asking price per unit, harvest date, quality indicators (organic, premium grade, delivery ready), high-definition crop photographs hosted on Cloudinary, and exact geographic locations.
* **Precise Geolocation & Interactive Map Selection:** The crop listing interface incorporates device GPS detection and interactive map selection (`flutter_map`) with automated reverse geocoding, enabling farmers to accurately record their farm location and allowing buyers to evaluate transport logistics.
* **Structured Inquiry & Offer Negotiation System:** To replicate and digitize authentic agricultural trading, AgriConnect introduces an inquiry-offer mechanism. Prospective buyers submit formal inquiries specifying requested quantities, proposed unit prices, desired delivery schedules, and descriptive notes. Farmers receive real-time notifications, review proposed offers against their asking prices, and formally accept or reject the proposal.
* **Direct In-App Communication (Chat):** Once an offer is accepted, the system establishes a secure, real-time in-app conversation thread between the farmer and buyer. This eliminates the uncertainty of unmonitored external phone calls and preserves a transparent negotiation and fulfillment history.
* **AI Fair Price Advisor:** To alleviate price opacity, the platform features an AI-driven advisory engine that evaluates historical market records, mandi trends, geographic locations, and crop types. The advisor presents farmers with estimated price ranges, percentage variances against prior-month benchmarks, confidence metrics, and contextual selling recommendations, providing data-backed guidance without deceptive claims of absolute certainty.
* **Agricultural Weather Forecasts:** Utilizing the OpenWeatherMap REST API, AgriConnect delivers real-time weather metrics (temperature, humidity, wind velocity, precipitation probability) and multi-day forecasts tailored to the user's current GPS location or designated district, empowering farmers to coordinate harvesting and logistics effectively.
* **Voice-Assisted Accessibility:** To ensure inclusivity for farmers with limited literacy, AgriConnect incorporates an on-device Speech-to-Text Voice Assistant, allowing users to search crops, filter categories, and execute app navigation via spoken voice commands.
* **Multi-Language and Theme Support:** The mobile client offers complete localization in English and Urdu alongside adaptive Light and Dark theme configurations, accommodating diverse user preferences and ambient lighting conditions in field environments.
* **Customer Support & Administrative Governance:** An integrated support ticketing module enables users to submit inquiries or report platform grievances. Concurrently, a secure Admin Dashboard equips administrators with real-time operational analytics, listing moderation capabilities, user account controls, and dispute resolution mechanisms.

---

## 4. Related System Analysis / Literature Review

Prior to developing AgriConnect, a comprehensive evaluation of existing digital platforms operating within Pakistan and internationally was conducted to identify functional gaps and architectural shortcomings in the agricultural domain:

1. **OLX Pakistan:** OLX is a prominent general-purpose online classifieds platform utilized across Pakistan [5]. While individuals occasionally list livestock or agricultural items, OLX lacks agriculture-specific attributes, standardized quantity units, harvest dates, or farm mapping. Furthermore, OLX does not support structured price bargaining or formal inquiry workflows; transactions rely entirely on unstructured direct calling, exposing farmers to price manipulation and frivolous inquiries.
2. **Daraz Pakistan:** Daraz is the largest business-to-consumer (B2C) e-commerce marketplace in Pakistan, primarily optimized for packaged retail goods, electronics, and apparel [6]. Its rigid warehousing, fixed retail pricing, and merchant fee structures make it fundamentally unsuitable for bulk, perishable agricultural crop trading, direct farmer-buyer bargaining, or regional mandi logistics.
3. **Crop2Cash (International):** Crop2Cash is a specialized agricultural fintech platform operating in West Africa that facilitates digital financial services and supply chain traceability for smallholders [7]. While technically advanced, Crop2Cash is not localized for Pakistan's agricultural governance, lacks integration with Pakistani mandi structures, does not support local languages (Urdu), and is inaccessible to domestic agricultural stakeholders.

### Table 1: Related System Analysis with Proposed Project Solution

| Application Name | Identified Weaknesses | Proposed AgriConnect Solution |
| :--- | :--- | :--- |
| **OLX Pakistan** | Generic classifieds platform; no agricultural parameters; lacks formal inquiry/offer workflows; relies on unstructured external phone calls; no price advisory or weather integration [5]. | Dedicated agricultural marketplace featuring structured crop parameters, GPS mapping, formal inquiry and offer acceptance workflows, in-app chat, AI price guidance, and weather data. |
| **Daraz Pakistan** | Consumer retail B2C model; fixed pricing with no bargaining; high vendor commission structures; unsuitable for bulk farm produce, harvest scheduling, or direct farmer communication [6]. | Direct peer-to-peer agricultural trading model; structured price negotiation; zero intermediary transaction fees; bulk unit support (maund, ton, kg); farmer-controlled listings. |
| **Crop2Cash (International)** | International platform tailored exclusively to foreign markets; inaccessible in Pakistan; lacks Urdu localization, local mandi integration, and regional price intelligence [7]. | Fully localized mobile application engineered for Pakistan's agricultural ecosystem; bilingual interface (English/Urdu); integrated domestic mandi pricing trends and localized weather. |

---

## 5. Advantages / Benefits of Proposed System

The implementation of AgriConnect yields concrete socio-economic and technological benefits across the agricultural value chain:

* **Direct Market Access and Intermediary Disintermediation:** Farmers connect directly with commercial buyers, food processors, and wholesalers, bypassing exploitative commission agents (*arthees*) and retaining equitable profit margins.
* **Enhanced Marketplace Transparency:** Open publication of crop details, quality grades, asking prices, and verified farm locations eliminates information monopolies and establishes a competitive, transparent trading environment.
* **Structured and Documented Price Bargaining:** The formal Inquiry & Offer workflow allows buyers to propose realistic purchase bids while empowering farmers to systematically review, accept, or decline offers prior to formal engagement.
* **Direct, Secure In-App Communication:** Real-time messaging enables buyers and farmers to clarify crop specifications, arrange inspection logistics, and coordinate delivery without disclosing private contact details or relying on fragmented external applications.
* **Empirical Market Price Guidance:** The AI Fair Price Advisor provides farmers with data-driven estimated price ranges, 30-day benchmarks, and confidence metrics derived from historical mandi data, mitigating distress selling without making unrealistic predictive guarantees.
* **Mitigation of Weather-Induced Losses:** Integrated real-time meteorological metrics and forecasts enable farmers to make timely decisions regarding harvesting, drying, packaging, and transporting produce.
* **Overcoming Digital Literacy Barriers:** The on-device Speech-to-Text Voice Assistant and native Urdu localization enable farmers with limited reading proficiency to navigate the marketplace effortlessly.
* **Operational Reliability and Cloud Scalability:** Enterprise-grade cloud infrastructure—including Supabase PostgreSQL, Cloudinary media delivery, Render cloud hosting, and Firebase notifications—ensures high availability, fast image rendering, and instant alerts.
* **Institutional Governance and Accountability:** Integrated Customer Support ticketing and an active Admin Moderation Dashboard ensure that fraudulent listings are eliminated, disputes are investigated, and user trust is safeguarded.

---

## 6. Scope

The functional scope of AgriConnect Version 2.0 encompasses thirteen cohesive system components:

### 6.1 User & Authentication Management
* Multi-role user registration supporting distinct **Farmer** and **Buyer** user profiles.
* Mandatory email verification via Time-based One-Time Password (OTP) validation.
* Secure stateless session management utilizing JSON Web Tokens (JWT via Django REST Framework SimpleJWT).
* Password recovery and reset mechanisms using cryptographically generated email OTPs.
* Client-side persistent token management and automated session expiration handling.

### 6.2 Crop Listing & Digital Management
* Comprehensive Create, Read, Update, Delete (CRUD) operations for agricultural listings.
* Standardized agricultural fields: Crop Name, Agricultural Category, Quantity Available, Unit of Measure (`kg`, `maund`, `ton`), Asking Price per Unit, Harvest Date, and Descriptive Notes.
* Domain-specific quality flags: Organic Certification, Premium Grade, and Delivery Readiness.
* High-performance multi-image capture and upload integrated with Cloudinary CDN storage.
* Farmer inventory management dashboard for updating listing status (`Active` / `Sold` / `Inactive`).

### 6.3 Marketplace Discovery, Search & Filtering
* Categorized browsing across major crop sectors (Grains, Pulses, Vegetables, Fruits, Cash Crops).
* Instant keyword searching across crop names, descriptions, and regional locations.
* Multi-criteria filtering by category, price boundaries, quantity thresholds, and geographic areas.
* Detailed crop view presenting high-resolution imagery, farmer credentials, quality badges, and location details.
* Buyer Favorites management enabling users to bookmark preferred listings for rapid access.

### 6.4 Inquiry & Offer Negotiation System
* Formal inquiry submission by authenticated buyers directly against active crop listings.
* Mandatory negotiation fields: Requested Quantity, Proposed Offered Price per Unit, Target Delivery Date, and Introductory Message.
* Dedicated inquiry tracking dashboard for farmers displaying incoming offers and buyer details.
* Farmer decision workflows: formal **Accept** or **Reject** action on pending inquiries.
* Inquiry lifecycle state management (`Pending`, `Accepted`, `Rejected`).

### 6.5 Direct In-App Communication & Chat
* Automated conversation thread initialization upon inquiry acceptance.
* Real-time message exchange between farmers and buyers through RESTful chat endpoints.
* Message history archiving, timestamping, sender/receiver identification, and unread message indicators.
* Direct access to conversation threads from inquiry detail screens and dedicated chat tabs.

### 6.6 Real-Time Push Notifications
* Push alert delivery powered by Firebase Cloud Messaging (FCM).
* Instant alerts dispatched for new inquiry submissions, offer acceptances, offer rejections, incoming chat messages, and administrative updates.
* Centralized in-app notification center allowing users to inspect and mark alerts as read.

### 6.7 AI Fair Price Advisor
* Analytical pricing advisory engine utilizing historical mandi data, regional pricing trends, crop category, and quantity parameters.
* Outputs: Estimated Market Price Range (PKR per unit), monthly percentage variation benchmark, confidence score indicator, 30-day recorded high, and tailored market recommendations.
* Academically grounded advisory model formulated to assist decision-making without guaranteeing future price outcomes.

### 6.8 Agricultural Weather Information
* Integration with the external OpenWeatherMap REST API.
* Current weather conditions (temperature, humidity, wind velocity, weather condition descriptions, and meteorological icons).
* Location-sensitive querying based on device GPS coordinates or selected Pakistani agricultural districts.
* Multi-day agricultural forecasts supporting harvest planning and produce transport protection.

### 6.9 Voice-Assisted Accessibility
* On-device speech recognition powered by the Flutter `speech_to_text` library.
* Hands-free voice querying for searching crops, applying category filters, and navigating interface modules.
* Designed specifically to enhance usability for rural producers with low literacy or limited smartphone familiarity.

### 6.10 Geolocation & Map-Based Location Services
* Device hardware GPS integration for automated latitude/longitude coordinate retrieval.
* Interactive map-based location picker utilizing Leaflet and OpenStreetMap tiles via `flutter_map`.
* Automated reverse geocoding transforming map coordinates into human-readable Pakistani addresses (Street, Area, Tehsil, District, Province).

### 6.11 Customer Support Helpdesk
* In-app support request submission form for reporting technical glitches, listing irregularities, or transaction disputes.
* Ticket tracking interface displaying previous user submissions with status tags (`Pending`, `In Progress`, `Resolved`).
* Backend support logging for administrative review and resolution.

### 6.12 Administration & Marketplace Governance
* Dedicated Admin Dashboard presenting aggregate operational metrics: Total Farmers, Total Buyers, Total Listed Crops, Total Inquiries, Active Listings, and Pending Reports.
* User account administration including status inspection, suspension, reactivation, and deletion.
* Crop listing oversight with administrative rights to moderate or remove violating produce listings.
* Dispute report review and support ticket management.

### 6.13 Multi-Language Localization & Adaptive UI
* Bilingual interface supporting complete translation in English and Urdu.
* Adaptive theming supporting high-contrast Light Mode and low-glare Dark Mode.
* Mobile-first responsive layouts optimized for diverse Android and iOS display densities.

---

## 7. Modules

### Module 1: Authentication & Role Management Module
The Authentication & Role Management Module governs identity verification and access security across AgriConnect [8]. Users register by providing their full name, email address, telephone number, password, and explicitly selecting their operational persona (**Farmer** or **Buyer**). To prevent fraudulent accounts, the system executes an automated email OTP verification routine before granting platform access.

Authentication is implemented via JSON Web Tokens (JWT) through Django REST Framework SimpleJWT. Upon successful authentication, the server generates cryptographically signed Access and Refresh tokens containing the user's encoded identifier and role. Subsequent requests to protected endpoints include the Bearer token within HTTP authorization headers. Role-based permission classes enforce strict boundary controls: only authenticated farmers can access crop creation endpoints, while buyers are restricted to browsing, searching, and submitting purchase inquiries. The module also provides automated password recovery via email OTP verification, safeguarding user accounts without administrative dependency.

### Module 2: User Profile Module
The User Profile Module enables registered users to view, manage, and update their personal, agricultural, and commercial information. Farmers maintain vital business details including farm name, regional address, contact telephone, and profile photograph. Buyers maintain purchasing preferences, business titles, and shipping addresses.

Profile media updates are handled through device image selection and dispatched to Cloudinary CDN storage, with the resulting secure media URL persisted in the PostgreSQL database. The module incorporates role-specific user settings, allowing users to toggle language preferences (English/Urdu), switch display themes (Light/Dark), access customer support, review historical activity, and securely log out by revoking active authentication tokens.

### Module 3: Crop Management Module
The Crop Management Module constitutes the operational core of AgriConnect's supply-side infrastructure, providing farmers with comprehensive CRUD capabilities over their agricultural inventory. When listing produce, farmers record essential agronomic parameters: crop title, agricultural classification (grains, fruits, vegetables, pulses, cash crops), quantity, unit of measurement (kg, maund, ton), asking price per unit, expected harvest date, and descriptive notes regarding quality and farming techniques.

The module supports specialized quality flags such as **Organic**, **Premium Grade**, and **Delivery Available**, which serve as searchable badges across the marketplace. High-resolution crop photographs captured via camera or gallery are uploaded directly to Cloudinary, ensuring fast mobile loading times and unburdening the relational database [9]. Furthermore, the module integrates device GPS sensing and an interactive map picker (`flutter_map`) with automated reverse geocoding, linking precise geographic coordinates and formatted district addresses to each crop listing. Farmers retain complete listing ownership and can edit prices, adjust remaining quantities, or mark listings as sold.

### Module 4: Browse & Search Module
The Browse & Search Module empowers buyers to explore, filter, and inspect agricultural listings across Pakistan through an intuitive, performant catalog interface. Buyers can browse predefined agricultural categories or utilize a real-time search bar to locate specific commodities by name, variety, or farming region.

The search engine incorporates multi-parameter filtering logic, allowing buyers to narrow results based on crop category, maximum and minimum price per unit, quantity thresholds, and geographic districts. Search results dynamically display thumbnail imagery, pricing, unit quantities, regional location, and verified farmer badges. Selecting a crop opens the comprehensive Detail Screen, displaying full-resolution image carousels, farmer identity credentials, agronomic descriptions, delivery specifications, and an immediate call-to-action button to initiate a price inquiry.

### Module 5: Inquiry & Offer Negotiation Module
The Inquiry & Offer Negotiation Module introduces a structured, transparent mechanism for commercial price bargaining that replicates authentic agricultural trading practices. Rather than relying on static, take-it-or-leave-it purchasing, buyers initiate formal negotiations directly from the crop detail view by submitting an inquiry that specifies:
1. Requested crop quantity (in designated units).
2. Proposed offered price per unit (PKR).
3. Proposed delivery or pickup date.
4. Explanatory message regarding purchase terms or logistics.

Upon submission, the inquiry is recorded in the PostgreSQL database with an initial status of `Pending` and linked directly to the target crop and the owning farmer. The farmer receives an instant notification and can review the offer within a dedicated Inquiries Dashboard, comparing the buyer's proposed price against their original asking price. The farmer has the authority to formally **Accept** or **Reject** the offer via dedicated REST endpoints (`/inquiries/{id}/accept/` and `/inquiries/{id}/reject/`). This structured workflow ensures that only committed, mutually agreed offers proceed to transaction finalization.

### Module 6: Direct Communication & In-App Chat Module
The Direct Communication & In-App Chat Module establishes a secure, real-time communication channel between farmers and buyers, replacing the dependency on unmonitored external phone calls or third-party messaging apps. Once a farmer accepts a buyer's inquiry, the platform automatically links the interaction to a dedicated conversation thread (`/chat/`).

The chat architecture utilizes RESTful message synchronization secured by JWT authentication. Both parties can exchange direct text messages to finalize transportation logistics, verify produce samples, and coordinate on-site inspections. The module manages complete message histories, chronological sequencing, sender role identification, and message read statuses (`/chat/{id}/read/`). By consolidating communication within the platform, AgriConnect safeguards user privacy, establishes transaction traceability, and mitigates commercial misunderstandings.

### Module 7: Notification Module
The Notification Module delivers timely, event-driven updates to users, ensuring sustained platform engagement and prompt transaction handling. Powered by Firebase Cloud Messaging (FCM), push notifications are automatically triggered by backend signals for critical events, including:
* Receipt of a new purchase inquiry or price offer (dispatched to the farmer).
* Formal acceptance or rejection of an inquiry (dispatched to the buyer).
* Transmission of a new chat message within an active conversation thread.
* Administrative announcements or listing moderation alerts [10].

Notifications are displayed as native system banner alerts when the application is backgrounded and cataloged within an in-app Notification Center, allowing users to review unread notifications and navigate directly to the relevant inquiry or chat screen with a single tap.

### Module 8: AI Fair Price Advisor Module
The AI Fair Price Advisor Module provides data-driven market intelligence to assist farmers in determining equitable, competitive asking prices for their agricultural commodities. Smallholder farmers often suffer from localized market manipulation due to lack of awareness regarding prevailing prices in major urban mandis. This module bridges that knowledge gap by analyzing historical market records, seasonal demand variations, regional mandi price trends, crop varieties, and volume quantities.

The user inputs the target crop type, quantity, and market location. The advisory engine processes these parameters against regional market data to output:
1. **Estimated Market Value Range:** A realistic price band (e.g., PKR 3,800 – 4,200 per maund).
2. **Monthly Price Trend Benchmark:** Percentage variance compared to the previous month (e.g., +5.2% vs. last month).
3. **Prediction Confidence Level:** A statistical confidence indicator (e.g., 85% confidence based on data density).
4. **30-Day Market High:** The peak recorded price within the regional mandi network over the preceding month.
5. **Contextual Market Recommendation:** Actionable advice (e.g., "Market demand in Sahiwal is optimal for selling Wheat; prices are expected to remain stable over the next two weeks").

The module serves strictly as an advisory decision-support tool; it does not claim 100% predictive certainty or guarantee future prices, thereby maintaining complete academic and technical integrity.

### Module 9: Weather Forecast Module
The Weather Forecast Module integrates real-time meteorological intelligence into the agricultural workflow, addressing the vulnerability of harvested crops to unexpected weather disruptions. Powered by the external OpenWeatherMap REST API, the module retrieves hyper-local atmospheric data based on the user's current GPS coordinates or a selected agricultural district.

Key meteorological indicators presented to users include:
* Current ambient temperature and "feels-like" metrics (°C).
* General weather conditions (e.g., Clear Sky, Rain, Thunderstorm) accompanied by visual icons.
* Relative atmospheric humidity percentage.
* Wind speed (m/s or km/h) and atmospheric pressure.
* Multi-day forecasts highlighting upcoming precipitation risks.

By consulting this module directly within AgriConnect, farmers can schedule crop harvesting, open-air sun drying, and transportation without risking moisture damage or transit spoilage.

### Module 10: Voice Assistant & Speech Recognition Module
The Voice Assistant & Speech Recognition Module enhances platform accessibility for rural farmers who may experience literacy challenges or find complex mobile keyboards cumbersome. Built using the Flutter `speech_to_text` library, the module interfaces with the mobile device's underlying speech recognition service.

Users can activate the voice assistant by tapping a prominent microphone icon, enabling hands-free operation to:
* Search for specific crops by voice (e.g., speaking *"Wheat"* or *"Cotton"*).
* Filter marketplace listings by commodity category.
* Navigate between primary application dashboards.

The module incorporates robust noise tolerance and session management, gracefully ignoring transient background noise in farm environments and providing visual feedback during active listening.

### Module 11: Customer Support Module
The Customer Support Module provides an integrated grievance redressal and technical assistance channel for all platform users. Accessible directly from the main navigation drawer and user profile screens, the module features a structured support ticket submission form where users describe their technical difficulties, account inquiries, or transactional disputes.

Submitted tickets are cataloged in the PostgreSQL database with an initial status of `Pending`. Users can view their previous support ticket history, complete with submission timestamps and dynamic status chips (`Pending`, `In Progress`, `Resolved`). This module establishes user trust and provides platform administrators with direct visibility into operational bottlenecks and user concerns.

### Module 12: Admin Management & Platform Moderation Module
The Admin Management & Platform Moderation Module delivers centralized operational oversight, ensuring marketplace integrity, regulatory compliance, and platform security. Rather than functioning as a theoretical concept, the admin module is a fully realized administrative suite accessible to authorized personnel.

Core administrative functionalities include:
* **Executive Metrics Dashboard:** Visual presentation of aggregate platform statistics, including Total Registered Farmers, Total Registered Buyers, Total Listed Crops, Total Active Inquiries, Active Listings, and Pending Reports, supplemented by interactive bar charts illustrating platform growth.
* **User Management:** Comprehensive inspection of registered farmer and buyer profiles, verification statuses, and account controls (suspension, reactivation, or account termination for policy violations).
* **Crop Listing Moderation:** Systematic review of all published marketplace listings, with the administrative authority to remove inappropriate, misleading, or duplicate crop postings.
* **Dispute and Report Moderation:** Review and investigation of user-reported listing violations and customer support inquiries to maintain a fair trading environment.

---

## 8. System Limitations / Constraints

To maintain academic and engineering rigor, the operational boundaries and technical constraints of AgriConnect Version 2.0 are explicitly defined:

1. **Mandatory Internet Connectivity:** The application requires an active internet connection (Wi-Fi or cellular data) for API communication, authentication verification, image retrieval from Cloudinary, real-time chat, and weather forecasting. Offline caching is restricted to session credentials and local user preferences.
2. **Exclusion of Direct Financial Transaction Processing:** AgriConnect functions as an agricultural discovery, negotiation, and communication marketplace. The platform intentionally excludes integrated banking gateways or in-app escrow payment processing due to regulatory constraints and the prevailing reliance on physical cash or direct bank transfers in Pakistan's agricultural trade.
3. **Advisory Nature of AI Pricing Guidance:** The AI Fair Price Advisor provides estimated market intelligence and pricing guidance derived from available historical mandi records and regional trends. It does not guarantee future market prices, nor does it represent an legally binding financial valuation.
4. **Dependence on External Third-Party APIs:** The availability and precision of localized weather forecasts and push notifications depend on the operational reliability and service quotas of external providers (OpenWeatherMap and Firebase Cloud Messaging).
5. **Speech Recognition Hardware Dependencies:** The performance of the Voice Assistant is contingent upon the user's smartphone microphone hardware, ambient agricultural noise levels, and the underlying mobile operating system's speech recognition language model.
6. **Academic Prototype Infrastructure:** The backend API and relational database are hosted on cloud platform tiers (Render and Supabase) suitable for academic demonstration, evaluation, and pilot testing, which may require horizontal scaling for nationwide enterprise deployment.

---

## 9. Software Process Methodology

The AgriConnect project was developed following the **Agile Software Development Methodology**, specifically leveraging the **Scrum framework** [11]. The iterative, incremental nature of Agile proved ideally suited for AgriConnect, as requirements evolved through ongoing field feedback from farmers, mandi commission agents, and academic supervisors.

The project lifecycle was partitioned into seven focused development sprints, each spanning two to three weeks:
* **Sprint 1 (Requirements Engineering & Architecture Design):** Conducted field interviews, drafted requirements specifications, designed the relational database schema, established the decoupled Flutter-Django architectural model, and configured cloud repositories.
* **Sprint 2 (Authentication & User Profile Systems):** Implemented multi-role registration (Farmer/Buyer), email OTP verification, JWT authentication via SimpleJWT, profile CRUD operations, and Cloudinary profile photo integration.
* **Sprint 3 (Crop Management & Media Storage):** Developed crop listing CRUD endpoints, implemented Cloudinary image upload workflows, integrated device GPS sensing, and developed the interactive Leaflet map location selector (`flutter_map`) with reverse geocoding.
* **Sprint 4 (Marketplace Discovery & Inquiry/Offer Workflow):** Built categorized marketplace browsing, multi-criteria filtering algorithms, keyword search, buyer favorites, and the structured Inquiry & Offer negotiation workflow (offer submission, farmer accept/reject endpoints).
* **Sprint 5 (Direct Chat & Real-Time Push Notifications):** Developed inquiry-linked in-app chat endpoints, message persistence, unread indicators, and Firebase Cloud Messaging (FCM) integration for real-time alerts.
* **Sprint 6 (AI Fair Price Advisor, Weather API & Voice Assistant):** Implemented the AI market price advisory module with confidence scoring and regional benchmarks, integrated the OpenWeatherMap REST API for localized forecasts, and integrated the Flutter `speech_to_text` voice assistant.
* **Sprint 7 (Admin Dashboard, Customer Support & System Testing):** Engineered the administrative metrics dashboard, listing moderation workflows, user management tools, customer support ticketing module, bilingual localization (English/Urdu), Light/Dark themes, and conducted comprehensive end-to-end testing and documentation refinement.

Continuous integration and frequent feedback loops ensured that functional discrepancies—such as the strategic prioritization of the high-utility AI Fair Price Advisor and inquiry-based negotiation—were incorporated systematically.

---

## 10. Tools and Technologies

The AgriConnect system leverages an enterprise-grade open-source technology stack, decoupling mobile presentation from scalable backend services:

### Table 2: Tools and Technologies Used in AgriConnect System

| Category | Technology / Tool Name | Version / Specification | Rationale & Functional Role |
| :--- | :--- | :--- | :--- |
| **Mobile Frontend** | Flutter Framework | 3.x (Dart 3.x) | Open-source UI software development kit used for building cross-platform, natively compiled mobile applications for Android and iOS with high-performance rendering. |
| **Programming Language** | Dart | 3.x | Object-oriented, type-safe language powering Flutter client logic, state management, and asynchronous network operations. |
| **Backend Framework** | Django | 5.2 / Current | High-level Python web framework providing architectural security, ORM data modeling, and robust administrative features. |
| **REST API Engine** | Django REST Framework (DRF) | 3.17 / Current | Toolkit for building secure, scalable, and serialized RESTful Web APIs connecting the mobile client to server resources. |
| **Authentication** | JSON Web Token (SimpleJWT) | Current | Stateless token authentication framework providing cryptographically signed access and refresh tokens with role-based authorization. |
| **Relational Database** | PostgreSQL | 15+ / Current | Robust, ACID-compliant relational database management system storing structured user accounts, crops, inquiries, and messages. |
| **Cloud Database Host** | Supabase | Managed Cloud | Cloud-hosted PostgreSQL service providing reliable database persistence, high availability, and automated connection pooling. |
| **Cloud Media Storage** | Cloudinary | REST API / SDK | Cloud-based media management platform providing optimized image transformation, rapid uploading, and CDN delivery for crop and profile photos. |
| **Backend Cloud Hosting** | Render | Cloud Platform | Cloud hosting environment used for deploying and executing the containerized Django REST Framework web service. |
| **Push Notification Service**| Firebase Cloud Messaging (FCM)| Google Cloud | Cross-platform messaging infrastructure used to deliver real-time push alerts for inquiries, offers, and chat messages. |
| **Weather Information API** | OpenWeatherMap API | 2.5 / 3.0 REST | External meteorological REST service providing real-time weather metrics and localized agricultural forecasts based on GPS coordinates. |
| **Speech Recognition** | Flutter `speech_to_text` | Current | Native mobile speech recognition plugin enabling hands-free voice search and voice-assisted navigation for rural users. |
| **Mapping & Geolocation** | `flutter_map` & `geocoding` | Current | Leaflet-based interactive mapping and reverse geocoding library for GPS farm location selection and address formatting. |
| **Data Analytics / ML** | Python, Scikit-learn, Pandas | 3.11+ / Current | Data analysis and machine learning libraries utilized for processing historical mandi price data and computing advisory benchmarks. |
| **API Development & Testing**| Postman | Latest | API testing suite utilized for testing endpoint payloads, verifying JWT authentication headers, and generating API documentation. |
| **Version Control** | Git & GitHub | Distributed / Cloud | Version control system and collaborative cloud repository hosting used for multi-developer tracking and source code management. |
| **Development IDEs** | Android Studio / VS Code | Latest | Integrated development environments used for Flutter mobile development, Django backend coding, and mobile device emulation. |
| **Documentation** | Microsoft Word / Markdown | 2021 / Current | Academic document preparation tools used for compiling formal project proposals, specifications, and defense presentations. |

---

## 11. Project Stakeholders and Roles

Successful implementation of AgriConnect involves distinct institutional, technical, and end-user stakeholders:

### Table 3: Project Stakeholders and their Roles

| Stakeholder | Role and Responsibilities |
| :--- | :--- |
| **Project Sponsor** | **COMSATS University Islamabad, Sahiwal Campus** — Provides academic oversight, departmental facilities, computational resources, and the formal evaluation framework for the Final Year Project. |
| **Project Supervisor** | **Ms. Hafsa Saleem** — Academic mentor providing technical guidance, architectural validation, milestone tracking, and formal approval of project deliverables and scope refinements. |
| **FYP Evaluation Committee** | Departmental faculty committee responsible for evaluating proposal presentations, mid-term milestones, technical documentation, code quality, and the final project defense. |
| **M. Abdullah** | **Lead Mobile Developer** — Responsible for Flutter client architecture, Authentication Module, User Profile Module, bilingual localization (English/Urdu), theme adaptation, and documentation. |
| **M. Ghous** | **Lead Backend Developer** — Responsible for Django REST Framework APIs, PostgreSQL database modeling, Crop Management CRUD endpoints, Search/Filter query logic, and Render deployment. |
| **M. Saad** | **Full-Stack & Integration Developer** — Responsible for Inquiry & Offer module integration, In-App Chat Module, Voice Assistant integration, OpenWeatherMap API, Cloudinary media storage, Admin Dashboard, Customer Support, and system testing. |
| **Farmers (End Users)** | Primary agricultural producers who utilize the mobile app to list harvest produce, specify farm GPS coordinates, review buyer price offers, chat with buyers, and access price and weather advisory. |
| **Buyers (End Users)** | Commercial consumers, wholesale traders, retail merchants, and institutional processors who browse crops, filter listings, submit price inquiries, and negotiate purchase terms via chat. |
| **Platform Administrator** | System administrator responsible for monitoring platform metrics, moderating crop listings, suspending violating accounts, and resolving customer support tickets. |

---

## 12. Team Members Individual Tasks / Work Division

To ensure clear accountability, project responsibilities were distributed across team members based on technical specialization:

### Table 4: Team Members Individual Tasks / Work Division

| Student Name | Registration Number | Primary Responsibility & Implemented Modules |
| :--- | :--- | :--- |
| **M. Abdullah** | **FA23-BSE-072** | **Mobile Architecture & Identity Management**<br>• **Module 1 (Authentication & Role Management):** Built Flutter UI for registration, role selection (Farmer/Buyer), login, email OTP verification, forgot password, and reset password screens.<br>• **Module 2 (User Profile Module):** Developed profile view/edit screens, role-specific navigation drawers, and account settings.<br>• **Client-Side Security:** Implemented persistent JWT storage, automatic token injection, and route authorization guards.<br>• **UI/UX & Localization:** Implemented English and Urdu translation keys (`LanguageProvider`) and Light/Dark theme switching.<br>• **Documentation:** Participated in scope document compilation and formatting. |
| **M. Ghous** | **FA23-BSE-118** | **Backend Architecture & Marketplace Engine**<br>• **Backend Infrastructure:** Configured Django REST Framework project architecture, environment settings, and cloud deployment on Render.<br>• **Database Engineering:** Designed relational schema in PostgreSQL (Supabase), including user models, crop models, category tables, and migration scripts.<br>• **Module 3 (Crop Management Backend):** Implemented RESTful CRUD endpoints for crop creation, editing, status toggling, and deletion.<br>• **Module 4 (Browse & Search Backend):** Developed multi-parameter filtering, search indexing, and pagination logic.<br>• **Inquiry Backend:** Engineered database models, relational foreign keys, and status mutation endpoints for the inquiry/offer workflow.<br>• **API Testing:** Authored Postman API collections and test scripts. |
| **M. Saad** | **FA23-BSE-135** | **Full-Stack Integration, Advisory & Utilities**<br>• **Module 5 (Inquiry & Offer Integration):** Developed buyer inquiry submission forms and farmer inquiry management screens.<br>• **Module 6 (Direct In-App Chat):** Implemented real-time chat service, message persistence, conversation list, and unread badges.<br>• **Module 7 (Notification Module):** Integrated Firebase Cloud Messaging (FCM) for mobile push notifications.<br>• **Module 8 (AI Fair Price Advisor):** Developed price advisory interface, historical mandi benchmark analytics, and confidence display.<br>• **Module 9 (Weather Forecast):** Integrated OpenWeatherMap REST API and developed agricultural weather screens.<br>• **Module 10 (Voice Assistant):** Implemented Flutter `speech_to_text` voice search and voice navigation service.<br>• **Location Services:** Integrated device GPS and `flutter_map` with reverse geocoding.<br>• **Module 11 & 12 (Customer Support & Admin):** Developed customer support ticketing and the full Admin metrics dashboard.<br>• **Cloud Storage:** Integrated Cloudinary API for crop and profile photo uploads.<br>• **Quality Assurance:** Conducted end-to-end system testing and technical documentation updates. |

---

## 13. Data Gathering Approach

To ensure that AgriConnect addresses genuine agricultural challenges rather than theoretical assumptions, an empirical data-gathering approach was executed across Sahiwal and adjacent agricultural districts (including Chichawatni and Okara) [12]:

1. **Face-to-Face Farmer Field Interviews:** The development team conducted structured and semi-structured interviews with smallholder farmers cultivating staple crops (wheat, rice, maize) and cash crops (cotton, sugarcane). These discussions documented critical pain points, including delayed price discovery, high transportation costs to regional mandis, arbitrary deductions by commission agents (*katoti*), and lack of direct contact with commercial buyers.
2. **Mandi Stakeholder Consultations:** Discussions were conducted with commission agents (*arthees*), wholesale grain merchants, and market committee personnel at the Sahiwal Grain Market. These consultations illuminated traditional transaction flows, informal price bargaining dynamics, produce lot grading criteria, and credit-settlement conventions, which informed the design of the Inquiry & Offer module.
3. **Secondary Agricultural Market Data Analysis:** Historical daily and seasonal wholesale crop pricing records were retrieved and reviewed from the Punjab Agriculture Marketing Information Service (AMIS) [3]. Analyzing these datasets provided empirical grounding for the pricing parameters, seasonal variances, and benchmark metrics utilized within the AI Fair Price Advisor module.
4. **User Experience & Accessibility Field Testing:** Prototype mockups and voice-search concepts were demonstrated to rural farmers with varying degrees of technological proficiency. User feedback highlighted the necessity of prominent visual icons, oversized touch targets, native Urdu terminology, and voice-input alternatives to standard keyboards, directly shaping AgriConnect's interface and localization design.

---

## 14. Concepts

The technical architecture of AgriConnect is founded upon ten core computer science and software engineering concepts:

### Concept 1: RESTful Web APIs & Mobile-Backend Architecture
Representational State Transfer (REST) is an architectural style governing networked client-server communications through standard stateless HTTP methods (`GET`, `POST`, `PATCH`, `PUT`, `DELETE`). In AgriConnect, the mobile presentation layer (Flutter) and backend business logic (Django REST Framework) are completely decoupled. The mobile client dispatches HTTP requests bearing JSON payloads to centralized API endpoints, and the server processes requests, executes business validations, interacts with the database, and returns standardized JSON responses. This decoupled architecture allows independent scaling, updates, and maintenance of client and server tiers without cross-layer breakage.

### Concept 2: Authentication & Role-Based Access Control (JWT)
JSON Web Tokens (JWT) provide a cryptographically secure, stateless authentication mechanism (RFC 7519) [8]. Upon verifying user credentials, the Django backend signs an encrypted Access Token containing claims (user ID, email, role, and expiration timestamp). The Flutter client caches this token and attaches it to the `Authorization: Bearer <token>` header of subsequent network calls. Role-Based Access Control (RBAC) enforces strict authorization: middleware and permission classes verify whether the requesting user possesses the necessary role (**Farmer**, **Buyer**, or **Admin**) before permitting privileged operations (e.g., publishing crops or moderating accounts).

### Concept 3: Relational Database Management (PostgreSQL & Supabase)
Data persistence in AgriConnect is managed via PostgreSQL, an enterprise-grade, ACID-compliant relational database management system hosted on Supabase. Relational modeling enforces referential integrity through foreign key constraints across relational entities (e.g., associating crops with farmers, inquiries with buyers and crops, and chat messages with active inquiries). Indexes on frequently queried attributes (crop category, district, status, creation timestamp) optimize search performance and query response times.

### Concept 4: Mobile UI/UX Design & Multi-Language Localization
Mobile User Interface and User Experience (UI/UX) engineering focuses on delivering intuitive, accessible, and responsive interfaces across diverse hardware profiles. In AgriConnect, interface layouts are structured to accommodate rural users with limited smartphone experience. Principles include generous touch targets, high-contrast visual hierarchies, and clear iconography. Furthermore, internationalization (i18n) is achieved via Flutter localization providers, enabling instantaneous runtime switching between English and Urdu without application restarts, ensuring comprehensive linguistic accessibility.

### Concept 5: Push Notifications (Firebase Cloud Messaging - FCM)
Firebase Cloud Messaging (FCM) is a cloud service developed by Google that enables cross-platform message dispatch to mobile client devices [10]. AgriConnect integrates FCM to maintain continuous user engagement without draining mobile battery through background polling. When significant business events occur on the backend (e.g., a buyer submits an inquiry or a farmer accepts an offer), Django dispatches a notification payload to FCM servers, which instantaneously route the notification to the target device's registered FCM token.

### Concept 6: Cloud-Based Media Storage & Delivery (Cloudinary)
Storing high-resolution multimedia files directly within relational databases causes severe database bloat, degrades query execution times, and inflates backup sizes. AgriConnect resolves this by integrating Cloudinary, an automated cloud media management platform [9]. Crop and user profile photographs captured on mobile devices are uploaded directly to Cloudinary's cloud storage via secure REST APIs. Cloudinary optimizes image compression, generates modern formats, and distributes media across global Content Delivery Networks (CDNs). Only the resulting lightweight HTTPS URLs are persisted in the PostgreSQL database, ensuring rapid rendering across mobile devices.

### Concept 7: Artificial Intelligence & Market Price Advisory
Artificial Intelligence and predictive data analytics are applied within AgriConnect to provide data-driven market price guidance. By analyzing multi-year historical wholesale price trends from regional mandis, seasonal supply fluctuations, and commodity-specific demand patterns, the AI Fair Price Advisor computes realistic price guidance bands for designated agricultural districts. The system calculates percentage variances against prior-month benchmarks, evaluates data density to output statistical confidence scores, and generates actionable market recommendations, thereby mitigating price opacity while adhering to academically honest advisory standards.

### Concept 8: Geolocation Services & Map-Based Location Selection
Geolocation services enable spatial awareness and logistical feasibility within the marketplace. AgriConnect leverages mobile device hardware GPS sensors alongside interactive Leaflet and OpenStreetMap tiles (`flutter_map`). When adding produce, farmers can either capture their immediate coordinates with a single tap or manually position a map marker on their farm boundaries. Reverse geocoding algorithms translate raw latitude and longitude coordinates into administrative addresses (Village, Tehsil, District, Province), providing buyers with geographic transparency for freight planning.

### Concept 9: Agricultural Weather Information Services
Agricultural production and post-harvest handling are intrinsically linked to meteorological conditions. AgriConnect integrates with the OpenWeatherMap REST API to retrieve real-time atmospheric data and multi-day meteorological forecasts [13]. By supplying geographic coordinates or district identifiers, the platform receives structured JSON telemetry encompassing ambient temperature, humidity percentages, wind velocities, and precipitation probabilities. This empowers farmers to coordinate harvesting, drying, and transit schedules to prevent crop spoilage.

### Concept 10: Speech Recognition & Voice Interaction
Speech recognition technology converts spoken acoustic signals into machine-readable digital text using acoustic and language models. AgriConnect utilizes the Flutter `speech_to_text` library to interface directly with on-device speech processing engines. This capability allows users to bypass keyboard text entry entirely, executing commodity searches and navigational commands through spoken voice queries. This feature significantly lowers the barrier to entry for smallholders possessing limited literacy or unfamiliarity with digital keyboard layouts.

---

## 15. Gantt Chart

The development and deployment of AgriConnect was executed across a 12-month academic timeline (April 2025 – March 2026), structured into parallel engineering workstreams:

```
+-----------------------------------+-----+---------+-----+-----+---------+-----+---------+-----------+
| Task / Workstream                 | Apr | May-Jun | Jul | Aug | Sep-Oct | Nov | Dec-Jan | Feb-March |
+-----------------------------------+-----+---------+-----+-----+---------+-----+---------+-----------+
| Scope Definition & Requirements   | [X] |         |     |     |         |     |         |           |
| Database Schema & Model Design    |     |   [X]   |     |     |         |     |         |           |
| Authentication & User Profiles    |     |         | [X] | [X] |         |     |         |           |
| Crop Management & Cloudinary      |     |         |     | [X] |   [X]   |     |         |           |
| Browse, Search & Filter Module    |     |         |     | [X] |   [X]   |     |         |           |
| Inquiry & Offer Negotiation       |     |         |     |     |   [X]   | [X] |         |           |
| Direct Chat & FCM Notifications   |     |         |     |     |   [X]   | [X] |         |           |
| AI Fair Price Advisor Engine      |     |         |     |     |         | [X] |   [X]   |           |
| Weather API & Voice Assistant     |     |         |     |     |         | [X] |   [X]   |           |
| Admin Dashboard & Customer Support|     |         |     |     |         |     |   [X]   |           |
| End-to-End Testing & Bug Fixing   |     |         |     |     |         |     |   [X]   |    [X]    |
| Documentation & Defense Prep      |     |         |     |     |         |     |   [X]   |    [X]    |
+-----------------------------------+-----+---------+-----+-----+---------+-----+---------+-----------+
```

<div align="center">

*Figure 1: AgriConnect Project Development Gantt Chart*

</div>

---

## 16. System Interface Mockups

The user interface of AgriConnect was designed and developed with a mobile-first philosophy, prioritizing clean visual hierarchy, generous touch areas, responsive cards, and full bilingual adaptation:

### Mockup 1: Splash & Onboarding Screens
The Splash and Onboarding interface greets new and returning users with AgriConnect branding and value propositions: direct crop sales without middlemen, competitive price discovery, and transparent farmer-buyer communication. Smooth carousel transitions and direct call-to-action buttons (*Skip*, *Next*, *Get Started*) guide users seamlessly toward authentication.

<div align="center">

*Figure 2: Splash & Onboarding Screens*

</div>

### Mockup 2: Login Screen
The Login interface provides secure access to the platform. Users select their operational persona (**Farmer** or **Buyer**) using a segmented selector, enter their registered email address and password, and authenticate. The screen includes direct navigation to the account registration screen and a **Forgot Password** recovery link for OTP-based password resets.

<div align="center">

*Figure 3: Login Screen*

</div>

### Mockup 3: Signup & Role Selection Screen
The Signup interface allows new users to establish an account by selecting their primary role (**Farmer** or **Buyer**), entering their Full Name, Email Address, Contact Telephone Number, and creating a secure password with confirmation. Form submissions trigger an automated email OTP verification routine before account activation.

<div align="center">

*Figure 4: Signup & Role Selection Screen*

</div>

### Mockup 4: Farmer Dashboard Screen
Upon successful authentication, farmers access the Farmer Dashboard. The interface displays an overview of active inventory, quick access to the **Add New Crop** workflow, recent inquiries received from buyers, shortcuts to the **AI Fair Price Advisor** and **Weather Forecast**, and bottom navigation linking to search, crop management, notifications, and profile settings.

<div align="center">

*Figure 5: Farmer Dashboard Screen*

</div>

### Mockup 5: Buyer Marketplace Browse Screen
The Buyer Browse interface enables commercial buyers to explore available produce across Pakistan. It features a prominent search bar supporting text and voice queries, category filter pills (Wheat, Rice, Corn, Vegetables, Fruits), dynamic sorting controls, and responsive cards displaying crop photography, unit prices, available volumes, and verified farm locations.

<div align="center">

*Figure 6: Buyer Marketplace Browse Screen*

</div>

### Mockup 6: Crop Upload & Location Selection Screen
The Crop Upload interface enables farmers to list produce with comprehensive agronomic specifications: crop name, category dropdown, price per unit, quantity available, unit of measurement, harvest date picker, and descriptive notes. The screen integrates Cloudinary image picking and interactive map location selection via GPS and `flutter_map` with automated reverse geocoding.

<div align="center">

*Figure 7: Crop Upload & Location Selection Screen*

</div>

### Mockup 7: Real-Time Notification Screen
The Notification interface consolidates all system alerts and updates in chronological order. Users receive real-time notifications for incoming buyer inquiries, offer acceptance/rejection decisions, new chat messages, and administrative announcements. Items are categorized with distinct visual icons and unread status indicators.

<div align="center">

*Figure 8: Real-Time Notification Screen*

</div>

### Mockup 8: User Profile & Settings Screen
The Profile interface provides personalized account governance for both farmers and buyers. Users view and edit their profile photograph, contact information, and business address. The screen provides quick access to the **Customer Support Helpdesk**, **Language Preferences (English/Urdu)**, **Theme Selection (Light/Dark)**, and secure session logout.

<div align="center">

*Figure 9: User Profile & Settings Screen*

</div>

---

## 17. Conclusion

AgriConnect delivers a practical, robust, and technologically advanced mobile agricultural marketplace designed specifically to address the structural inefficiencies, intermediary exploitation, and market price opacity that undermine Pakistan's agricultural sector. By bridging smallholder farmers and commercial buyers within a transparent digital ecosystem, the platform eliminates unnecessary commission agents, preserves agricultural profit margins, and fosters an equitable trading environment.

The platform distinguishes itself from conventional e-commerce solutions through domain-specific agricultural innovations: a formal **Inquiry & Offer Negotiation System** that provides structured price bargaining, direct **In-App Chat** that establishes secure communication and transaction traceability, an **AI Fair Price Advisor** that delivers empirical market guidance without unrealistic claims of certainty, hyper-local **Agricultural Weather Forecasts** that mitigate harvest losses, and a hands-free **Voice Assistant** with bilingual English/Urdu support that empowers rural producers of all literacy levels.

Constructed on a scalable, decoupled architecture combining Flutter, Django REST Framework, Supabase PostgreSQL, Cloudinary, and Firebase Cloud Messaging, AgriConnect demonstrates both engineering excellence and high socio-economic relevance. The project successfully fulfills the requirements of the Final Year Project curriculum at COMSATS University Islamabad, Sahiwal Campus, providing an impactful technological blueprint for modernizing agricultural marketing in Pakistan.

---

## 18. References

* **[1]** Government of Pakistan, *"Pakistan Economic Survey 2023-24,"* Ministry of Finance, Economic Adviser's Wing, Islamabad, Pakistan, 2024.
* **[2]** S. Khan and M. Ali, *"Challenges in Agricultural Supply Chain Management in Pakistan,"* *International Journal of Supply Chain Management*, vol. 10, no. 2, pp. 45–52, 2021.
* **[3]** Directorate of Agriculture (Economics & Marketing) Punjab, *"Agricultural Marketing Information Service (AMIS),"* Government of the Punjab, Lahore, Pakistan, 2024. [Online]. Available: `http://www.amis.pk`.
* **[4]** M. Ahmad and H. Raza, *"Digital Agriculture in Pakistan: Opportunities and Challenges,"* *Asian Journal of Agriculture and Rural Development*, vol. 12, no. 1, pp. 33–41, 2022.
* **[5]** OLX Pakistan, *"Online Classifieds Marketplace,"* 2024. [Online]. Available: `https://www.olx.com.pk`.
* **[6]** Daraz Pakistan, *"E-commerce Shopping Platform,"* 2024. [Online]. Available: `https://www.daraz.pk`.
* **[7]** Crop2Cash, *"Digital Financial Services for Farmers,"* 2024. [Online]. Available: `https://www.crop2cash.com.pk`.
* **[8]** M. Jones, J. Bradley, and N. Sakimura, *"JSON Web Token (JWT),"* Internet Engineering Task Force (IETF) RFC 7519, May 2015. [Online]. Available: `https://datatracker.ietf.org/doc/html/rfc7519`.
* **[9]** Cloudinary Inc., *"Cloudinary Media Management and Image Optimization Documentation,"* 2024. [Online]. Available: `https://cloudinary.com/documentation`.
* **[10]** Google LLC, *"Firebase Cloud Messaging Documentation,"* Google Cloud Platform, 2024. [Online]. Available: `https://firebase.google.com/docs/cloud-messaging`.
* **[11]** K. Beck et al., *"Manifesto for Agile Software Development,"* Agile Alliance, 2001. [Online]. Available: `https://agilemanifesto.org`.
* **[12]** J. W. Creswell, *"Research Design: Qualitative, Quantitative, and Mixed Methods Approaches,"* 5th ed., Thousand Oaks: SAGE Publications, 2018.
* **[13]** OpenWeather Ltd., *"OpenWeatherMap API Documentation & Agricultural Forecasts,"* 2024. [Online]. Available: `https://openweathermap.org/api`.
* **[14]** Flutter Authors, *"Flutter Documentation: Cross-Platform Application Development,"* Google LLC, 2024. [Online]. Available: `https://flutter.dev/docs`.

---

## 19. Plagiarism Report

Attach the Plagiarism report of your project scope document from library staff of turnitin tool (`http://turnitin.com`).

