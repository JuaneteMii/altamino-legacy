#import "AAChatUI.h"

void AAEditMessage(NDCChatMessageListViewController *chat, NDCChatMessage *message) {
  id<AAChatSource> source = chat.dataSource;
  if (![source isKindOfClass:%c(NDCChatMessageListViewDataSource)] ||
      ![source.threadID isEqualToString:message.threadID] || chat.presentedViewController) return;
  id<AAContext> context = source.context;
  if (![context.session.userID isEqualToString:message.userID]) return;
  id<AABuilder> builder = AABuild(chat,message);
  UIAlertController *alert = [UIAlertController
      alertControllerWithTitle:AALocalizedString(@"chat.edit") message:nil
      preferredStyle:UIAlertControllerStyleAlert];
  [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
    field.text = AAOriginalText(message);
  }];
  [alert addAction:[UIAlertAction actionWithTitle:AALocalizedString(@"button.cancel")
                                           style:UIAlertActionStyleCancel handler:nil]];
  __weak UITextField *input = alert.textFields.firstObject;
  [alert addAction:[UIAlertAction actionWithTitle:AALocalizedString(@"button.save")
      style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
    NSString *text = input.text;
    if (![text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length ||
        [text isEqualToString:AAOriginalText(message)]) return;
    NSString *path = [NSString stringWithFormat:@"chat/thread/%@/message/%@",
                      message.threadID, message.messageID];
    AAPost(builder, path, @{@"content":text}, ^(NSDictionary *response) {
      NSDictionary *updated = response[@"message"];
      if (![updated isKindOfClass:NSDictionary.class] ||
          ![message.messageID isEqual:updated[@"messageId"]]) {
        AANotice(chat, AALocalizedString(@"chat.editFailed"));
        return;
      }
      NDCChatMessage *replacement = [[%c(NDCChatMessage) alloc] initFromDict:updated];
      if (replacement && chat.dataSource == source) [source updateMessage:replacement];
    });
  }]];
  [chat presentViewController:alert animated:YES completion:nil];
}

%hook NDCChatMessageBaseTableCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
  NDCChatMessageBaseTableCell *cell = %orig;
  for (NSNumber *direction in @[@(UISwipeGestureRecognizerDirectionRight),
                                 @(UISwipeGestureRecognizerDirectionLeft)]) {
    UISwipeGestureRecognizer *gesture = [[UISwipeGestureRecognizer alloc]
        initWithTarget:cell action:@selector(aa_swipe:)];
    gesture.direction = direction.unsignedIntegerValue;
    [cell.contentView addGestureRecognizer:gesture];
  }
  return cell;
}

%new
- (void)aa_swipe:(UISwipeGestureRecognizer *)gesture {
  @try {
    if (![self respondsToSelector:@selector(message)]) return;
    NDCChatMessage *message = [self message];
    if (!message || ![message respondsToSelector:@selector(messageID)] || !message.messageID.length) return;
    if ([message respondsToSelector:@selector(isDeleted)] && message.isDeleted) return;
    if ([message respondsToSelector:@selector(isHidden)] && message.isHidden) return;
    UIResponder *parent = self;
    while (parent && ![parent isKindOfClass:%c(NDCChatMessageListViewController)]) {
      parent = parent.nextResponder;
    }
    if (!parent) return;
    if (gesture.direction == UISwipeGestureRecognizerDirectionRight) {
      if ([self respondsToSelector:@selector(replyChatMessage:)]) [self replyChatMessage:gesture];
    } else if ([message respondsToSelector:@selector(type)] && message.type == 0 &&
               (![message respondsToSelector:@selector(media)] || !message.media) &&
               [message respondsToSelector:@selector(content)] && message.content.length &&
               !AAIsViewOnce(message)) {
      AAEditMessage((NDCChatMessageListViewController *)parent, message);
    }
  } @catch (NSException *e) {
    return;
  }
}
%end
