import localUnitTest from './LocalUnit.test';
import respParserTest from './RespParser.test';
import respEncoderTest from './RespEncoder.test';
import redactTest from './Redact.test';

export default function testsuite() {
  localUnitTest();
  respParserTest();
  respEncoderTest();
  redactTest();
}
