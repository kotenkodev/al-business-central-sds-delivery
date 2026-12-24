namespace MsdsDispatch.Test.Demo;

/// <summary>
/// The texts of the manual checks. The data of each check is created in "MSDS Demo Prepare".
/// </summary>
codeunit 50574 "MSDS Demo Scenarios"
{
    var
        PostingAreaTok: Label '1 Posting', Locked = true;
        DocumentAreaTok: Label '2 Documents', Locked = true;
        QueueAreaTok: Label '3 Queue and sending', Locked = true;

    /// <summary>
    /// Adds new checks and refreshes the texts of the existing ones. Results and notes of the tester stay.
    /// </summary>
    procedure LoadScenarios()
    begin
        LoadPostingScenarios();
        LoadDocumentScenarios();
        LoadQueueScenarios();
    end;

    local procedure LoadPostingScenarios()
    begin
        SetScenario('01', PostingAreaTok, 'Chemical twice and a normal item',
            'An invoice has the same chemical on two lines and an item that needs no SDS.',
            '1. Open Sales Document and post the invoice.|2. Open Dispatches.|3. Process Now.',
            'One dispatch, Queued, with one line for item A. After Process Now it is Sent.');
        SetScenario('02', PostingAreaTok, 'Order invoiced in parts',
            'An order has two chemicals. Only the first one is shipped and invoiced now: line B has 0 in Qty. to Ship and Qty. to Invoice.',
            '1. Open Sales Document and post the order (Ship and Invoice). If the Review Assistant of the Lipnus Extension stops it, fill in the fields it names or dismiss its findings.|2. Open Dispatches and look at the lines.|3. Open the order again, enter 1 in Qty. to Ship and Qty. to Invoice of line B and post it.',
            'After step 1 the dispatch has only item A. After step 3 there is a second dispatch with only item B.');
        SetScenario('03', PostingAreaTok, 'Repeat purchase',
            'The customer already received the active SDS with an earlier invoice (the Sent dispatch).',
            '1. Open Sales Document and post the invoice.|2. Open Dispatches.',
            'There is no new dispatch: every SDS version is sent to a customer once.');
        SetScenario('04', PostingAreaTok, 'Customer does not get SDS',
            'MSDS Dispatch Enabled is off on the customer card.',
            '1. Open Sales Document and post the invoice.|2. Open Dispatches.',
            'There is no dispatch.');
        SetScenario('05', PostingAreaTok, 'SDS is missing and activated later',
            'The item needs an SDS, but it only has a draft.',
            '1. Open Sales Document and post the invoice.|2. Open Dispatches: look at the error.|3. Open Safety Data Sheets, select the draft and choose Activate.|4. Open Dispatches again, then Process Now.',
            'After step 1 the dispatch is Failed with Missing MSDS. Activate says that 1 failed dispatch will be retried. After Yes the dispatch is Queued without a manual Retry, then Sent.');
        SetScenario('06', PostingAreaTok, 'One of two SDS is missing',
            'The posted invoice has item A with an active SDS and item B with a draft.',
            '1. Open Dispatches and look at the lines.|2. Open Safety Data Sheets, open the one of item B and activate its draft.|3. Open Dispatches again.',
            'First the whole dispatch is Failed: line A is Ready, line B is Missing, and nothing is sent. After step 2 it is Queued and both lines are Ready.');
        SetScenario('07', PostingAreaTok, 'Customer without email',
            'The posted invoice is for a customer whose card has no email.',
            '1. Open Dispatches: look at the error.|2. Open Customers and enter an email.|3. Open Dispatches, select the dispatch and choose Retry.',
            'First the dispatch is Failed with No recipient email. After Retry it is Queued with the new email.');
        SetScenario('08', PostingAreaTok, 'No email and no SDS',
            'The posted invoice has both problems.',
            '1. Open Dispatches: look at the error.|2. Open Safety Data Sheets and activate the draft.|3. Open Dispatches: look at the error again.|4. Enter an email on the customer card and choose Retry.',
            'The first error names both problems. After step 2 the dispatch is still Failed, now only because of the email. After step 4 it is Queued.');
        SetScenario('09', PostingAreaTok, 'Language of the country of delivery',
            'The item has an English and a German SDS. Customer C1 is in the German country, customer C2 is in the Ukrainian country.',
            '1. Open Dispatches and look at Language Code and the lines of both dispatches.',
            'C1 is Queued with DEU and the German file. C2 is Failed with Missing MSDS: another language is never sent instead.');
        SetScenario('10', PostingAreaTok, 'Country without an MSDS language',
            'The customer is in country DEMO-NO, which has no MSDS language.',
            '1. Open Dispatches: look at the error.|2. Open Countries/Regions and enter ENU as the MSDS language of DEMO-NO.|3. Open Dispatches and choose Retry.',
            'First the dispatch is Failed and the error names country DEMO-NO. After Retry it is Queued with ENU.');
    end;

    local procedure LoadDocumentScenarios()
    begin
        SetScenario('11', DocumentAreaTok, 'Safety Data Sheets: status and views',
            'Six items: A active, B active and valid for 10 more days, C active but past its date, D expired, E draft, F with version 1.0 superseded by 2.0.',
            '1. Open Safety Data Sheets.|2. Look at Languages, Status and Drafts. Open F.|3. Close the list, choose Run Expiry Check here and open the list again.|4. Search for Safety Data Sheets and try the views With Drafts, Expired, Without Active Version and Without Items.',
            'A, B, C and F are Active in green with ENU. D is Expired in red and E is Draft, both without a language. The card of F shows only version 2.0. After step 3 C is Expired, B is still Active. Each view shows only what its name says.');
        SetScenario('12', DocumentAreaTok, 'Version history',
            'The item has versions 1.0 and 2.0 (superseded) and 3.0 (active).',
            '1. Open Safety Data Sheets: the card has one version.|2. Choose Show History.|3. Choose the file name of version 1.0, then its version number.|4. Open Items, open the card and choose the text in Safety Data Sheets.',
            'First only 3.0 is shown, after step 2 also 1.0 and 2.0, with who created and activated them and when. Activate is grey for all three. The file name opens the PDF, the version number opens the version. The item card shows ENU and opens only the SDS of this item.');
        SetScenario('13', DocumentAreaTok, 'Revision Date when activating',
            'Version 2.0 is active, its revision date is 10 days ago. Drafts: 3.0 without a date, 4.0 older, 5.0 with the same date, 6.0 newer.',
            '1. Open Safety Data Sheets.|2. Activate 3.0, 4.0, 5.0 and 6.0, in this order.',
            '3.0: error, Revision Date must have a value. 4.0: error, earlier than the date of 2.0. 5.0 and 6.0: activated, and each one replaces the version before it, which is then only in Show History.');
        SetScenario('14', DocumentAreaTok, 'New version for earlier buyers',
            'C1 and C2 bought the item and received the English 1.0. C3 received the German one. C4 bought it too but has no email now. English 2.0 is a draft.',
            '1. Open Safety Data Sheets and activate 2.0.|2. Read the question, choose No, look at the status.|3. Activate again and choose Yes.|4. Open Dispatches, then Process Now.',
            'The question says 2 customers. After No nothing changes. After Yes there are 2 new dispatches with reason Update, for C1 and C2 only. Process Now sends them.');
        SetScenario('15', DocumentAreaTok, 'PDF file of a draft',
            'The draft has no file.',
            '1. Open Safety Data Sheets and activate the draft.|2. Choose Download Sample PDF here. Choose the version number of the draft, then Upload PDF.|3. Rename any text file to .pdf and upload it.|4. Preview, download, then Activate.',
            'Step 1: error about the missing file. Step 3: error, not a valid PDF, and the first file stays. Step 4: the file opens and the version becomes Active.');
    end;

    local procedure LoadQueueScenarios()
    begin
        SetScenario('16', QueueAreaTok, 'Two invoices wait in the queue',
            'The customer bought the same item twice before anything was sent.',
            '1. Open Dispatches: two are Queued.|2. Process Now.|3. Open Dispatches and look at the line of the second one.',
            'The first dispatch is Sent, the second is Skipped and its line is Already Received.');
        SetScenario('17', QueueAreaTok, 'New version while a dispatch waits',
            'An invoice dispatch is Queued with version 1.0. Version 2.0 is a draft.',
            '1. Open Safety Data Sheets, activate 2.0 and choose Yes.|2. Process Now.|3. Open Dispatches and look at the lines.',
            'The invoice dispatch is Sent with version 2.0. The Update dispatch is Skipped, because the customer has just received 2.0.');
        SetScenario('18', QueueAreaTok, 'SDS expires while a dispatch waits',
            'The dispatch is Queued. The version was valid until yesterday.',
            '1. Process Now.|2. Open Dispatches.',
            'The dispatch is Failed with Missing MSDS. An expired version is not sent.');
        SetScenario('19', QueueAreaTok, 'Email changes while a dispatch waits',
            'The dispatch is Queued with the old email.',
            '1. Open Customers and change the email.|2. Process Now.|3. Open Dispatches.',
            'The dispatch is Sent to the new email.');
        SetScenario('20', QueueAreaTok, 'Interrupted sending',
            'Both dispatches are Processing: C1 for 2 hours (the session ended), C2 for a few minutes (still being sent).',
            '1. Process Now.|2. Open Dispatches.|3. Retry the dispatch of C1.',
            'C1 is Failed with Sending was interrupted, so a person decides about sending it again. C2 stays Processing. After Retry C1 is Queued.');
        SetScenario('21', QueueAreaTok, 'Retry of several dispatches',
            'Three dispatches are Failed because there was no email. C1 and C2 have an email now, C3 has none.',
            '1. Open Dispatches, select all three and choose Retry.',
            'The message says: Queued again 2, Still failed 1.');
        SetScenario('22', QueueAreaTok, 'Mail server does not work',
            'One dispatch is Queued.',
            '1. Choose Use Failing Sender.|2. Process Now several times, look at Open Dispatches after each run.|3. Choose Use Test Sender, Retry the dispatch and Process Now.',
            'Retry Count grows and the dispatch stays Queued until Max Retries in MSDS Setup (3), then it is Failed with Simulated failure. After step 3 it is Sent.');
        SetScenario('23', QueueAreaTok, 'Dispatch list: colours and views',
            'Five dispatches, one in each status.',
            '1. Open Dispatches.|2. Look at the order, the colours and the customer names.|3. Try the views Failed, Queued and Sent.|4. Open a card and choose Show Invoice.',
            'The newest is first. Failed is red, Sent is green, Skipped is grey. Retry is grey except for Failed. The card has the status at the top and opens the posted invoice.');
        SetScenario('24', QueueAreaTok, 'MSDS Dispatch is turned off',
            'One dispatch is Queued and one invoice is not posted.',
            '1. Open MSDS Setup and turn Enabled off.|2. Process Now.|3. Open Sales Document and post the invoice.|4. Open Dispatches.|5. Turn Enabled on again.',
            'Process Now says that MSDS Dispatch is turned off. The first dispatch stays Queued and the invoice creates no dispatch.');
        SetScenario('25', QueueAreaTok, 'Real email',
            'One dispatch with two documents. This is the only check that sends a real email, so it needs an email account in BC.',
            '1. Open Customers and enter your own email.|2. Choose Use Email.|3. Process Now. It sends the whole queue, so read the question first.|4. Look at the email.|5. Choose Use Test Sender.',
            'One email with two PDF files. The text names the invoice, both items and their versions.');
        SetScenario('26', QueueAreaTok, 'Send by hand',
            'The customer already received the SDS of item A with an invoice. Item B was never sold to this customer.',
            '1. Choose Use Test Sender.|2. Open Customers, open the card and choose Send MSDS.|3. Change the email, choose OK, select both documents and choose OK.|4. Open Dispatches.|5. Open Safety Data Sheets, open the one of item A, choose Send to Customer and select the same customer.',
            'The email and the language are filled in from the customer. After step 3 there is a new Sent dispatch with reason Manual, both items and the changed email. Step 5 adds one more. The email on the customer card stays the same.');
        SetScenario('27', QueueAreaTok, 'One SDS for three items',
            'Items A, B and C share one SDS. The customer bought all three and received version 1.0. Version 2.0 is a draft.',
            '1. Open Dispatches and look at the lines.|2. Open Safety Data Sheets: one card with three items.|3. Select version 2.0 and choose Activate, then Yes.|4. Open Dispatches, then Process Now.',
            'The Sent dispatch has three lines with the same SDS No., the email had one PDF. The question says 1 customer. After Yes there is one Update dispatch with three lines, not three dispatches.');
        SetScenario('28', QueueAreaTok, 'Item without an SDS, then with two',
            'The posted invoice has an item that is linked to no SDS. The SDS MSDSDEMO-28-S1 and MSDSDEMO-28-S2 are active.',
            '1. Open Dispatches: look at the error.|2. Open Items, open the card and choose No SDS in Safety Data Sheets.|3. Choose Add Existing SDS and select MSDSDEMO-28-S1 and MSDSDEMO-28-S2.|4. Process Now.|5. Open Dispatches and look at the lines.',
            'First the dispatch is Failed with Items without an SDS. After step 3 the item card shows ENU and the dispatch is Queued without a manual Retry. After step 4 it is Sent with two lines for the item, one for each SDS.');
        SetScenario('29', DocumentAreaTok, 'New version in one window',
            'Version 1.0 is active and the customer received it.',
            '1. Choose Download Sample PDF here.|2. Open Safety Data Sheets, select 1.0 and choose New Version.|3. Choose OK without a file.|4. Choose the PDF, enter today as Revision Date, choose OK and answer No.|5. Select the draft, choose Activate and answer Yes.|6. Open Dispatches, then Process Now.',
            'The window has the language ENU and the next version number. Step 3: an error, and the window stays open. After No the version is kept as a draft. After Yes it is Active, 1.0 is only in Show History, and there is one Update dispatch, then Sent.');
        SetScenario('30', DocumentAreaTok, 'New SDS from the item card',
            'The item needs an SDS and has none. An invoice for it is posted.',
            '1. Choose Download Sample PDF here.|2. Open Dispatches: look at the error.|3. Open Items, open the card and choose No SDS in Safety Data Sheets.|4. Choose New SDS, choose the PDF, the language ENU and today as Revision Date, then OK and Yes.|5. Close the window, look at the item card, then Open Dispatches.',
            'The name of the SDS is filled in from the item, and it gets the next free number. The question says that 1 failed dispatch will be retried. The item card shows ENU in green and the dispatch is Queued.');
    end;

    local procedure SetScenario(ScenarioCode: Code[10]; AreaText: Text[50]; NameText: Text[100]; DescriptionText: Text[500]; StepsText: Text; ExpectedText: Text[2048])
    var
        MSDSDemoScenario: Record "MSDS Demo Scenario";
        LineFeed: Text[1];
        IsNew: Boolean;
    begin
        LineFeed[1] := 10;
        IsNew := not MSDSDemoScenario.Get(ScenarioCode);
        if IsNew then
            MSDSDemoScenario.Code := ScenarioCode;
        MSDSDemoScenario."Area" := AreaText;
        MSDSDemoScenario.Name := NameText;
        MSDSDemoScenario.Description := DescriptionText;
        MSDSDemoScenario.Steps := CopyStr(StepsText.Replace('|', LineFeed), 1, MaxStrLen(MSDSDemoScenario.Steps));
        MSDSDemoScenario."Expected Result" := ExpectedText;
        if IsNew then
            MSDSDemoScenario.Insert()
        else
            MSDSDemoScenario.Modify();
    end;
}
