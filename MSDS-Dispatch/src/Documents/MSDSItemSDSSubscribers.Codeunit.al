namespace MsdsDispatch.Documents;

using MsdsDispatch.Dispatch;

/// <summary>
/// A failed dispatch can wait for a link between an item and its SDS. These are events, not table triggers, because
/// the retry reads the links and must see the change.
/// </summary>
codeunit 50517 "MSDS Item SDS Subscribers"
{
    Access = Internal;

    [EventSubscriber(ObjectType::Table, Database::"MSDS Item SDS", OnAfterInsertEvent, '', false, false)]
    local procedure RetryAfterInsert(var Rec: Record "MSDS Item SDS"; RunTrigger: Boolean)
    begin
        RetryWaitingDispatches(Rec, Rec."Item No.", RunTrigger);
    end;

    [EventSubscriber(ObjectType::Table, Database::"MSDS Item SDS", OnAfterDeleteEvent, '', false, false)]
    local procedure RetryAfterDelete(var Rec: Record "MSDS Item SDS"; RunTrigger: Boolean)
    begin
        RetryWaitingDispatches(Rec, Rec."Item No.", RunTrigger);
    end;

    [EventSubscriber(ObjectType::Table, Database::"MSDS Item SDS", OnAfterRenameEvent, '', false, false)]
    local procedure RetryAfterRename(var Rec: Record "MSDS Item SDS"; var xRec: Record "MSDS Item SDS"; RunTrigger: Boolean)
    begin
        RetryWaitingDispatches(Rec, Rec."Item No.", RunTrigger);
        if xRec."Item No." <> Rec."Item No." then
            RetryWaitingDispatches(Rec, xRec."Item No.", RunTrigger);
    end;

    local procedure RetryWaitingDispatches(var ItemSDS: Record "MSDS Item SDS"; ItemNo: Code[20]; RunTrigger: Boolean)
    var
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
    begin
        if (not RunTrigger) or ItemSDS.IsTemporary() then
            exit;
        MSDSDispatchMgt.RetryDispatchesWaitingForItem(ItemNo);
    end;
}
